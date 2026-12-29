# mini-ops

A small self-hosted operations environment, built to practise the daily work of running Linux services: containers, monitoring, backups with restore tests, patching, automation and documentation.

Runs in GitHub Codespaces (Ubuntu 24.04) with Docker Compose.

## Architecture

| Service | Image | Port | Purpose |
|---|---|---|---|
| web | nginx:1.27-alpine | 8080 | Static website (site/) |
| monitor | louislam/uptime-kuma:1 | 3001 | Uptime monitoring and alerts |
| oracle | gvenzl/oracle-free:23-slim | 1521 | Oracle Database Free (data in the named volume oracle-data) |

## Repository layout

| Path | Content |
|---|---|
| docker-compose.yml | Service definitions |
| site/ | Website content |
| scripts/backup.sh | Backup with SHA-256 checksum and retention of the 7 latest backups |
| scripts/restore-test.sh | Verifies that the latest backup can actually be restored |
| scripts/update.sh | Safe update routine: backup, patch, health check, log |
| scripts/dns-check.sh | DNS lookup report for a domain (A, MX, NS, TXT and more) |
| db/ | SQL files for the Oracle schema, test data, indexes, views, queries and privileges |
| scripts/db_*.sh | Database setup, users, Data Pump backup, restore test and health check |
| ansible/ | Playbook that sets up and verifies the environment |
| docs/ | Incident log, update log, restore test log and privilege test |

## Quick start

    cp .env.example .env    # then set your own passwords in .env
    docker compose up -d
    curl http://localhost:8080

All docker compose commands need .env, which is ignored by git. The passwords are only read when the database is first created.

The first start of Oracle takes a couple of minutes. When `docker compose ps oracle` shows healthy, log in with the APP_USER from .env:

    docker exec -it oracle sqlplus <APP_USER>@//localhost:1521/FREEPDB1

Uptime Kuma runs on port 3001. The HTTP monitor checks http://web:80, since containers reach each other by service name on the Docker network.

## Backups

    ./scripts/backup.sh
    ./scripts/restore-test.sh

The restore test verifies the checksum, compares the restored files with the originals, confirms that the monitoring database is included, and serves the restored site on port 8081. Results are appended to docs/restore-tests.log.

These scripts back up the website and the monitoring data. The Oracle database has its own backup, see [Database](#database).

## Updates

    ./scripts/update.sh

Order: backup first, then system packages (apt), then container images, then a health check. Every run is logged in docs/update-log.md.

## Automation (Ansible)

    ansible-playbook -i ansible/inventory.ini ansible/site.yml

The playbook ensures folders, script permissions and .gitignore rules, starts the containers, checks that the website responds, waits until Oracle is healthy and runs the database health check. It is idempotent: a second run reports changed=0.

## Database

Oracle Database Free (26ai) runs in the `oracle` container. The application data lives in the pluggable database FREEPDB1, in the schema owned by APP_USER. Data files are stored in the named volume `oracle-data`, so they survive when the container is recreated.

### Schema: a small warehouse

| Table | Content |
|---|---|
| artiklar | Items: item number (unique), name, unit, minimum stock |
| lagerplatser | Storage locations: zone, shelf, max capacity |
| saldon | Stock per item and location (composite primary key, foreign keys to both) |
| arenden | Support tickets, optionally linked to an item |

Constraints: primary and foreign keys, UNIQUE, NOT NULL and CHECK (for example allowed units and statuses, no negative stock). Indexes on the foreign key columns and on ticket status. The view `v_lagerstatus` shows total stock per item and flags items below their minimum.

### Set up from scratch

    ./scripts/db_setup.sh    # drops and recreates tables, data, indexes and view (asks for "yes")
    ./scripts/db_users.sh    # creates roles and users, run again after db_setup.sh

| File | Purpose |
|---|---|
| db/00_reset.sql | Drops the view and tables |
| db/01_schema.sql | Tables and constraints |
| db/02_data.sql | Test data: 40 items, 30 locations, 108 stock rows, 40 tickets |
| db/03_index_vyer.sql | Indexes and the view v_lagerstatus |
| db/04_fragor.sql | Example queries: JOIN, GROUP BY/HAVING, subquery, RANK(), a transaction with ROLLBACK, EXPLAIN PLAN before and after an index |
| db/05_behorigheter.sql | Roles and users with least privilege, plus audit queries |

### Users and privileges

| Role | Privileges | User |
|---|---|---|
| lager_las | SELECT on all tables and the view | rapport_user (reporting, read only) |
| lager_skriv | SELECT, plus INSERT and UPDATE on saldon and arenden | app_user (application) |

No user gets DELETE or DDL rights. The test in docs/behorighet-test.md shows that rapport_user can read but gets an error on UPDATE and DELETE. Passwords are read from .env and never written to committed files.

### Backup and restore

    ./scripts/db_backup.sh          # Data Pump export of the schema to backups/db/, with SHA-256 checksum, keeps 7
    ./scripts/db_restore_test.sh    # imports the latest dump into a test schema and compares row counts

The export uses `flashback_time=systimestamp`, so all tables are consistent with each other. The restore test verifies the checksum, imports with REMAP_SCHEMA into a temporary schema, compares the row count of every table with the original and appends PASSED or FAILED to docs/restore-tests.log.

To restore a single dropped table, copy the dump into the container's DATA_PUMP_DIR and run `impdp ... tables=<SCHEMA>.<TABLE>`. This was tested on 2026-12-29, see docs/incident-log.md.

Data Pump is a logical backup: it can restore single tables or schemas, but only to the time of the export. A production database would also use RMAN (physical backup with archived redo logs) for point-in-time recovery of the whole database.

### Monitoring

- Uptime Kuma checks TCP port `oracle:1521` every 60 seconds.
- `./scripts/db_health.sh` logs in through the listener, runs `SELECT 1 FROM dual` and checks tablespace usage in `DBA_TABLESPACE_USAGE_METRICS`. Exit code 0 = OK, 1 = a tablespace over 85 %, 2 = the database does not answer. Results go to logs/db-health.log.

The port check alone is not enough: the listener opens port 1521 before the database is open, so the health check runs a real query.

## DNS

    ./scripts/dns-check.sh <domain>

Looks up A, AAAA, CNAME, MX, NS and TXT records with dig and writes a report to docs/. Example: docs/dns-report-ju.se.md shows that mail is handled by Microsoft 365 (MX) and that the domain uses a strict SPF policy (-all).

## Runbook: website down

1. Check the alert in Uptime Kuma and note the time.
2. Run `docker ps` to see if the web container is running.
3. Check the logs: `docker logs web --tail 50`
4. Restart: `docker start web` or `docker compose up -d`
5. Verify with `curl http://localhost:8080` and wait for the monitor to turn green.
6. If the site content is broken, restore it from the latest backup.
7. Document what happened in docs/incident-log.md.

## Runbook: database not answering

Work from the outside in: container, then listener, then database, then disk. Note the time of each step for the incident log.

1. **Alert.** Check Uptime Kuma (monitor "mini-ops oracle") and note when it went down. Confirm with `./scripts/db_health.sh` (exit code 2 = no answer).
2. **Container.** Run `docker ps -a --filter name=oracle`.
   - Exited: start it with `docker start oracle`, or `docker compose up -d` if it was removed.
   - Up but `(unhealthy)` or `(health: starting)`: Oracle may still be starting, wait 1 to 2 minutes and check again.
   - Error such as `RWLayer ... unexpectedly nil`: recreate the container with `docker compose rm -f oracle` and `docker compose up -d oracle`. The data is in the volume and survives (see the incident on 2026-12-29).
3. **Logs.** Run `docker logs oracle --tail 100` and look for:
   - `DATABASE IS READY TO USE!` and `FREEPDB1 opened read write`: the database is up, so check the connection details and passwords in .env.
   - `ORA-` errors, for example ORA-00600 (internal error) or ORA-04031 (out of shared memory).
   - `Beginning crash recovery`: the last stop was not clean, wait until `Completed crash recovery`.
   - The full alert log is in the container: `/opt/oracle/diag/rdbms/free/FREE/trace/alert_FREE.log`.
4. **Listener and PDB.** Error ORA-12514 means the listener is up but FREEPDB1 is not registered yet: wait and try again. Check with `docker exec oracle lsnrctl status`.
5. **Disk.** Run `df -h /` and `docker system df`. Oracle stops writing when the disk is full. The health check also warns when a tablespace is over 85 %.
6. **Verify.** `./scripts/db_health.sh` returns exit code 0, the Kuma monitor is green, and a query works: `SELECT COUNT(*) FROM saldon;` as APP_USER.
7. **Restore if data is lost.** Restore a single table from the latest dump with `impdp ... tables=<SCHEMA>.<TABLE>`, or check the recycle bin first: `FLASHBACK TABLE <table> TO BEFORE DROP;`. Run `./scripts/db_restore_test.sh` before trusting an older dump.
8. **Document** what happened in docs/incident-log.md.

## Author

Musee Mengsteab – B.Sc. Computer Engineering (Embedded Systems), Jönköping University
github.com/musee-00
