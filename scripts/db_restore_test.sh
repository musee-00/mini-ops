#!/usr/bin/env bash
# Verifies that the latest Data Pump backup can be restored: checks the SHA-256 checksum,
# imports it into a separate test schema (REMAP_SCHEMA) and compares the row count of every table.
# The real schema is never touched. Exits with an error if anything does not match.
set -euo pipefail
cd "$(dirname "$0")/.."

LATEST=$(ls -1t backups/db/lager-*.dmp | head -n1)
FILE=$(basename "$LATEST")
echo "Testing restore of: $LATEST"

sha256sum -c "$LATEST.sha256"

sysdba() { docker exec -i oracle sqlplus -s / as sysdba; }
SRC=$(docker exec oracle bash -c 'echo "$APP_USER"' | tr '[:lower:]' '[:upper:]')
DST="${SRC}_RESTORE"

DPDIR=$(sysdba <<'SQL' | tr -d '[:space:]'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER = FREEPDB1;
SELECT directory_path FROM dba_directories WHERE directory_name = 'DATA_PUMP_DIR';
SQL
)

drop_test_schema() {
  sysdba <<SQL >/dev/null
ALTER SESSION SET CONTAINER = FREEPDB1;
DROP USER IF EXISTS $DST CASCADE;
SQL
}
drop_test_schema

echo "Importing into test schema $DST"
docker cp -q "$LATEST" "oracle:$DPDIR/$FILE"
docker exec -u 0 oracle chown oracle "$DPDIR/$FILE"
docker exec -e FILE="$FILE" -e SRC="$SRC" -e DST="$DST" oracle bash -c 'impdp "system/\"$ORACLE_PASSWORD\"@//localhost:1521/FREEPDB1" \
  directory=DATA_PUMP_DIR dumpfile="$FILE" logfile=restore-test.log remap_schema="$SRC:$DST"' >/dev/null 2>&1 || true
docker exec oracle bash -c "grep -E 'imported|completed' '$DPDIR/restore-test.log'" || true
docker exec oracle rm -f "$DPDIR/$FILE" "$DPDIR/restore-test.log"

# Row count per table in the real schema and in the restored copy.
RESULT=$(sysdba <<SQL
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER = FREEPDB1;
-- Turned on after the container switch, which resets it.
SET SERVEROUTPUT ON
DECLARE
  a NUMBER; b NUMBER; bad NUMBER := 0; n NUMBER := 0;
BEGIN
  FOR t IN (SELECT table_name FROM dba_tables WHERE owner = '$SRC' ORDER BY table_name) LOOP
    n := n + 1;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM "$SRC"."' || t.table_name || '"' INTO a;
    BEGIN
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM "$DST"."' || t.table_name || '"' INTO b;
    EXCEPTION WHEN OTHERS THEN b := -1;
    END;
    IF a <> b THEN bad := bad + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(t.table_name, 16) || ' original ' || LPAD(a, 5) || '   restored ' || LPAD(b, 5) || CASE WHEN a = b THEN '   OK' ELSE '   MISMATCH' END);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE(CASE WHEN bad = 0 AND n > 0 THEN 'ALL TABLES MATCH' ELSE 'TABLES DIFFER: ' || bad END);
END;
/
SQL
)
echo "$RESULT"
drop_test_schema
echo "Test schema $DST removed"

if ! grep -q "ALL TABLES MATCH" <<<"$RESULT"; then
  echo "$(date -Is) DB RESTORE TEST FAILED for $LATEST" | tee -a docs/restore-tests.log
  exit 1
fi
echo "$(date -Is) DB RESTORE TEST PASSED for $LATEST" | tee -a docs/restore-tests.log
