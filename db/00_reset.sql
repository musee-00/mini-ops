-- Tar bort vyn och tabellerna, så att databasen kan byggas upp från noll.
-- Omvänd ordning mot 01_schema.sql: tabeller som pekar på andra tas bort först.
DROP VIEW IF EXISTS v_lagerstatus;
DROP TABLE IF EXISTS arenden PURGE;
DROP TABLE IF EXISTS saldon PURGE;
DROP TABLE IF EXISTS lagerplatser PURGE;
DROP TABLE IF EXISTS artiklar PURGE;
