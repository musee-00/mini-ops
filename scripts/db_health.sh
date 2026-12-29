#!/usr/bin/env bash
# Health check for the Oracle database.
# 1) Can we log in through the listener and run a query?  2) How full are the tablespaces?
# Exit codes (same idea as Nagios): 0 = OK, 1 = WARNING (tablespace over limit), 2 = CRITICAL (database not answering).
set -uo pipefail
cd "$(dirname "$0")/.."

LIMIT=85
LOG=logs/db-health.log
mkdir -p logs

log() { echo "[$(date -Is)] $*" | tee -a "$LOG"; }

# 1. Real query through the listener, as the app user. -L = do not ask for a password again if login fails.
ANSWER=$(timeout 30 docker exec -i oracle bash -c \
  'sqlplus -s -L "$APP_USER/$APP_USER_PASSWORD@//localhost:1521/FREEPDB1"' <<'SQL' 2>&1
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
SELECT 1 FROM dual;
EXIT
SQL
)
ANSWER=$(echo "$ANSWER" | tr -s '[:space:]' ' ' | sed 's/^ //; s/ $//')   # one line, single spaces

if [ "$ANSWER" != "1" ]; then
  log "CRITICAL database not answering: ${ANSWER:0:150}"
  exit 2
fi
log "OK database answers (SELECT 1 FROM dual)"

# 2. Tablespace usage. used_percent is measured against the max size the files may grow to.
USAGE=$(docker exec -i oracle sqlplus -s / as sysdba <<'SQL'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER = FREEPDB1;
SELECT tablespace_name || ' ' || ROUND(used_percent, 1)
FROM dba_tablespace_usage_metrics
ORDER BY used_percent DESC;
SQL
)

STATUS=0
while read -r TS PCT; do
  [ -z "${TS:-}" ] && continue
  case "$TS" in Session*) continue ;; esac   # skip "Session altered."
  if awk -v p="$PCT" -v l="$LIMIT" 'BEGIN { exit !(p > l) }'; then
    log "WARNING tablespace $TS is ${PCT}% full (limit ${LIMIT}%)"
    STATUS=1
  else
    log "OK tablespace $TS ${PCT}%"
  fi
done <<< "$USAGE"

exit $STATUS
