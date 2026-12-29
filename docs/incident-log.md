# Incident log


## 2026-11-25 – Planned outage test (web)
- **Detected:** 23:02:31 by Uptime Kuma (monitor "mini-ops web" went Down, "timeout exceeded")
- **Cause:** Web container stopped on purpose with `docker stop web` to test alerting
- **Action:** Restarted with `docker start web`
- **Result:** Monitor back to Up, alerting confirmed working



## 2026-12-29 – Planned accident test (database)
- **Detected:** 17:38 when I ran `DROP TABLE saldon` as MUSA. Queries failed with ORA-00942 (table does not exist) and the view `v_lagerstatus` failed with ORA-04063 (view has errors)
- **Cause:** Table dropped on purpose to practise restoring from backup
- **Action:** Copied `backups/db/lager-20261229-173303.dmp` into the container and ran `impdp` with `tables=MUSA.SALDON`, so only the lost table was restored
- **Result:** Restored 17:42:52 (about 5 minutes). 108 rows back, view `v_lagerstatus` VALID again, grants to `lager_las` and `lager_skriv` restored
- **Lesson:** `DROP TABLE` cannot be undone with `ROLLBACK`. A tested backup made the recovery quick and safe



## 2026-12-29 – Planned outage test (database)
- **Detected:** 19:05:17 by Uptime Kuma (monitor "mini-ops oracle", TCP port oracle:1521, "Request timeout")
- **Cause:** Oracle container stopped on purpose with `docker stop oracle` to test alerting
- **Action:** Restarted with `docker start oracle`
- **Result:** Monitor back to Up 19:06:22, container healthy, alerting confirmed working