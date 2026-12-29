-- Roller och användare med minsta behörighet. Körs som DBA via scripts/db_users.sh,
-- som skickar in &agare (tabellernas ägare) och lösenorden från .env.
-- Kan köras flera gånger: användare och roller tas bort och skapas igen.
SET VERIFY OFF
ALTER SESSION SET CONTAINER = FREEPDB1;
ALTER SESSION SET CURRENT_SCHEMA = &agare;

-- Städa bort det som finns sedan förra körningen
DROP USER IF EXISTS rapport_user CASCADE;
DROP USER IF EXISTS app_user CASCADE;
DROP ROLE IF EXISTS lager_las;
DROP ROLE IF EXISTS lager_skriv;

-- 1. Roller
CREATE ROLE lager_las;
CREATE ROLE lager_skriv;

-- 2a. lager_las: får läsa alla fyra tabeller och vyn.
GRANT SELECT ON artiklar TO lager_las;
GRANT SELECT ON lagerplatser TO lager_las;
GRANT SELECT ON saldon TO lager_las;
GRANT SELECT ON arenden TO lager_las;
GRANT SELECT ON v_lagerstatus TO lager_las;

-- 2b. lager_skriv: får läsa allt, och lägga till och ändra saldon och ärenden. Ingen DELETE.
GRANT SELECT, INSERT, UPDATE ON saldon TO lager_skriv;
GRANT SELECT, INSERT, UPDATE ON arenden TO lager_skriv;
GRANT SELECT ON artiklar TO lager_skriv;
GRANT SELECT ON lagerplatser TO lager_skriv;
GRANT SELECT ON v_lagerstatus TO lager_skriv;


-- 3a. rapport_user: logga in och få rollen lager_las.
CREATE USER rapport_user IDENTIFIED BY "&rapport_pw";
GRANT CREATE SESSION TO rapport_user;
GRANT lager_las TO rapport_user;

-- 3b. app_user: logga in och få rollen lager_skriv. Lösenordet heter &app_pw.

CREATE USER app_user IDENTIFIED BY "&app_pw";
GRANT CREATE SESSION TO app_user;
GRANT lager_skriv TO app_user;  


-- 4. Granskning: vem har vilka rättigheter?
SET PAGESIZE 100
COLUMN grantee FORMAT A14
COLUMN granted_role FORMAT A14
COLUMN table_name FORMAT A14
COLUMN privilege FORMAT A10

-- 4a. Vilka roller har rapport_user, app_user och lager_skriv? Sortera efter grantee.
SELECT grantee, granted_role
FROM dba_role_privs
WHERE grantee IN ('RAPPORT_USER', 'APP_USER', 'LAGER_SKRIV')
ORDER BY grantee, granted_role; 

-- 4b. Vilka tabellrättigheter har lager_las och lager_skriv? Sortera efter grantee, table_name och privilege.
SELECT grantee, table_name, privilege
FROM dba_tab_privs
WHERE grantee IN ('LAGER_LAS', 'LAGER_SKRIV')
ORDER BY grantee, table_name, privilege;    
