# Behörighetstest: rapport_user

**Datum:** 2026-12-29
**Syfte:** visa att `rapport_user`, som bara har rollen `lager_las`, kan läsa men inte ändra eller ta bort data.
**Uppsättning:** `db/05_behorigheter.sql`, körd med `scripts/db_users.sh`.

## Resultat

| Försök | Förväntat | Resultat |
|---|---|---|
| `SELECT COUNT(*) FROM musa.saldon;` | Tillåtet | 108 rader |
| `UPDATE musa.saldon SET antal = 0;` | Stoppas | `ORA-41900: missing UPDATE privilege` |
| `DELETE FROM musa.arenden;` | Stoppas | `ORA-41900: missing DELETE privilege` |

Testet godkänt. I äldre Oracle-versioner heter samma fel `ORA-01031: insufficient privileges`.

## Utskrift från SQL*Plus

```
SQL> SELECT COUNT(*) FROM musa.saldon;

  COUNT(*)
----------
       108

SQL> UPDATE musa.saldon SET antal = 0;
UPDATE musa.saldon SET antal = 0
            *
ERROR at line 1:
ORA-41900: missing UPDATE privilege on "MUSA"."SALDON"

SQL> DELETE FROM musa.arenden;
DELETE FROM musa.arenden
                 *
ERROR at line 1:
ORA-41900: missing DELETE privilege on "MUSA"."ARENDEN"
```
