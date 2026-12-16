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
| ansible/ | Playbook that sets up and verifies the environment |
| docs/ | Incident log, update log and restore test log |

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

The Oracle database is not included in these backups yet.

## Updates

    ./scripts/update.sh

Order: backup first, then system packages (apt), then container images, then a health check. Every run is logged in docs/update-log.md.

## Automation (Ansible)

    ansible-playbook -i ansible/inventory.ini ansible/site.yml

The playbook ensures folders, script permissions and .gitignore rules, starts the containers and checks that the website responds. It is idempotent: a second run reports changed=0.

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

## Author

Musee Mengsteab – B.Sc. Computer Engineering (Embedded Systems), Jönköping University
github.com/musee-00
