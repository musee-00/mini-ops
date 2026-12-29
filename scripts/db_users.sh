#!/usr/bin/env bash
# Creates the roles and users in db/05_behorigheter.sql. Passwords come from .env.
set -euo pipefail
cd "$(dirname "$0")/.."

# Read one value from .env without running the file as a script.
env_value() {
  grep -E "^$1=" .env | tail -n1 | cut -d= -f2- | tr -d '\r'
}

for KEY in APP_USER RAPPORT_USER_PASSWORD LAGER_APP_PASSWORD; do
  if [ -z "$(env_value "$KEY")" ]; then
    echo "Missing $KEY in .env (see .env.example)"
    exit 1
  fi
done

# The values go in on stdin, so the passwords never show up in the process list.
{
  echo "WHENEVER SQLERROR EXIT FAILURE"
  echo "DEFINE agare = $(env_value APP_USER)"
  echo "DEFINE rapport_pw = $(env_value RAPPORT_USER_PASSWORD)"
  echo "DEFINE app_pw = $(env_value LAGER_APP_PASSWORD)"
  cat db/05_behorigheter.sql
  echo
} | docker exec -i oracle sqlplus -s / as sysdba

echo "Users and roles created: OK"
