#!/usr/bin/env bash
# Logical backup of the warehouse schema with Data Pump (expdp).
# Dump and log go to backups/db/ with a timestamp, plus a SHA-256 checksum. Keeps the 7 latest.
set -euo pipefail
cd "$(dirname "$0")/.."

BACKUP_DIR=backups/db
KEEP=7
NAME="lager-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"

# Where Data Pump writes its files inside the container.
DPDIR=$(docker exec -i oracle sqlplus -s / as sysdba <<'SQL' | tr -d '[:space:]'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER = FREEPDB1;
SELECT directory_path FROM dba_directories WHERE directory_name = 'DATA_PUMP_DIR';
SQL
)

echo "[$(date -Is)] Exporting schema with Data Pump"
# flashback_time: all tables are exported as they were at the same moment.
docker exec -e NAME="$NAME" oracle bash -c 'expdp "system/\"$ORACLE_PASSWORD\"@//localhost:1521/FREEPDB1" \
  schemas="$APP_USER" directory=DATA_PUMP_DIR dumpfile="$NAME.dmp" logfile="$NAME.log" \
  flashback_time=systimestamp' >/dev/null 2>&1 || true

# Copy dump and log out of the container, then remove them there.
docker cp -q "oracle:$DPDIR/$NAME.log" "$BACKUP_DIR/" || true
docker cp -q "oracle:$DPDIR/$NAME.dmp" "$BACKUP_DIR/" || true
docker exec oracle rm -f "$DPDIR/$NAME.dmp" "$DPDIR/$NAME.log"

if ! grep -q "successfully completed" "$BACKUP_DIR/$NAME.log" 2>/dev/null; then
  echo "BACKUP FAILED, see $BACKUP_DIR/$NAME.log"
  exit 1
fi
grep "exported" "$BACKUP_DIR/$NAME.log"

sha256sum "$BACKUP_DIR/$NAME.dmp" > "$BACKUP_DIR/$NAME.dmp.sha256"
echo "[$(date -Is)] Backup created: $BACKUP_DIR/$NAME.dmp ($(du -h "$BACKUP_DIR/$NAME.dmp" | cut -f1))"

ls -1t "$BACKUP_DIR"/lager-*.dmp | tail -n +$((KEEP+1)) | while read -r old; do
  rm -f "$old" "$old.sha256" "${old%.dmp}.log"
  echo "Removed old backup: $old"
done
