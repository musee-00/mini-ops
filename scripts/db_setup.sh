#!/usr/bin/env bash
# Rebuilds the warehouse schema from scratch: reset, tables, test data, indexes and view.
set -euo pipefail
cd "$(dirname "$0")/.."

# Reads SQL on stdin. The login comes from the container's own environment (.env).
run_sql() {
  docker exec -i oracle bash -c 'sqlplus -s -L "$APP_USER/$APP_USER_PASSWORD@//localhost:1521/FREEPDB1"'
}

echo "WARNING: this deletes all data in artiklar, lagerplatser, saldon and arenden."
read -rp "Type yes to continue: " ANSWER
if [ "$ANSWER" != "yes" ]; then
  echo "Cancelled, nothing was changed."
  exit 1
fi

for FILE in db/00_reset.sql db/01_schema.sql db/02_data.sql db/03_index_vyer.sql; do
  echo "== $FILE =="
  # Stop at the first SQL error instead of continuing with a half-built schema.
  { echo "WHENEVER SQLERROR EXIT FAILURE ROLLBACK"; cat "$FILE"; echo; } | run_sql
done

echo "== Check =="
run_sql <<'SQL'
WHENEVER SQLERROR EXIT FAILURE
SELECT (SELECT COUNT(*) FROM artiklar)     AS artiklar,
       (SELECT COUNT(*) FROM lagerplatser) AS platser,
       (SELECT COUNT(*) FROM saldon)       AS saldon,
       (SELECT COUNT(*) FROM arenden)      AS arenden
FROM dual;
SQL
echo "Database setup finished: OK"
