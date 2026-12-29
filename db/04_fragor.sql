-- Frågor mot lagret. Ändrar ingen data i del 1.
SET PAGESIZE 100
SET LINESIZE 150
COLUMN namn FORMAT A30
COLUMN titel FORMAT A35

-- Del 1: WHERE och ORDER BY

-- 1a. Vilka artiklar räknas i meter? Visa artikelnummer och namn, i bokstavsordning efter namn.

SELECT artikelnummer, namn
FROM artiklar
WHERE enhet = 'm'
ORDER BY namn;
 
-- 1b. Vilka lagerplatser har plats för fler än 200? Visa platskod och max_antal, störst först.

SELECT platskod, max_antal
FROM lagerplatser
WHERE max_antal > 200
ORDER BY max_antal DESC;

-- 1c. Vilka ärenden är nya? Visa titel och skapad_datum, nyast först.

SELECT titel, skapad_datum
FROM arenden
WHERE status = 'ny'
ORDER BY skapad_datum DESC;

-- Del 2: JOIN över tre tabeller
-- 2a. Var ligger headseten? Visa namn, platskod och antal, i ordning efter platskod.

SELECT a.namn, l.platskod, s.antal
FROM artiklar a
JOIN saldon s ON s.artikel_id = a.artikel_id
JOIN lagerplatser l ON l.plats_id = s.plats_id
WHERE a.namn LIKE 'Headset'
ORDER BY l.platskod;



-- 2b. Vad ligger på plats A-01? Visa platskod, namn och antal, störst antal först.

SELECT l.platskod, a.namn, s.antal
FROM lagerplatser l
JOIN saldon s ON s.plats_id = l.plats_id
JOIN artiklar a ON a.artikel_id = s.artikel_id
WHERE l.platskod = 'A-01'
ORDER BY s.antal DESC;

-- Del 3: GROUP BY och HAVING

-- 3a. Hur mycket ligger det totalt på varje lagerplats? Visa platskod och summan, lägst först.
SELECT l.platskod, SUM(s.antal) AS total_antal
FROM lagerplatser l
JOIN saldon s ON s.plats_id = l.plats_id
GROUP BY l.platskod
ORDER BY total_antal ASC;

-- 3b. Vilka lagerplatser har ett saldo under 20 totalt? Samma som 3a, men bara de platserna.

SELECT l.platskod, SUM(s.antal) AS total_antal
FROM lagerplatser l
JOIN saldon s ON s.plats_id = l.plats_id
GROUP BY l.platskod
HAVING SUM(s.antal) < 20
ORDER BY total_antal ASC;


-- Del 4: Subquery och analytisk funktion

-- 4a. Vilka artiklar har en högre beställningsgräns (min_antal) än genomsnittet? Visa namn och min_antal, högst först.
SELECT namn, min_antal
FROM artiklar
WHERE min_antal > (SELECT AVG(min_antal) FROM artiklar)
ORDER BY min_antal DESC;


-- 4b. Gör en topplista över artiklarna efter min_antal, högst först. Visa placering, namn och min_antal.
SELECT namn, min_antal, RANK() OVER (ORDER BY min_antal DESC) AS placering
FROM artiklar
ORDER BY placering; 

-- Del 5: Transaktion med UPDATE, DELETE och ROLLBACK
-- Slutar med ROLLBACK, så att filen kan köras utan att ändra datan.
update saldon
set antal = antal - 10
where artikel_id = 39 and plats_id = (select plats_id from lagerplatser where platskod = 'A-01');
-- 5a. Plocka 10 arbetshandskar från A-01 (artikel 39, plats 1).
SELECT * FROM saldon WHERE artikel_id = 39 AND plats_id = (SELECT plats_id FROM lagerplatser WHERE platskod = 'A-01');

-- 5b. Visa antalet. Ska vara 18.
SELECT antal FROM saldon WHERE artikel_id = 39 AND plats_id = (SELECT plats_id FROM lagerplatser WHERE platskod = 'A-01');

-- 5c. Ta bort handskarna från A-01.
DELETE FROM saldon WHERE artikel_id = 39 AND plats_id = (SELECT plats_id FROM lagerplatser WHERE platskod = 'A-01');
-- 5d. Räkna varorna på A-01. Ska vara 2.
SELECT COUNT(*) FROM saldon WHERE plats_id = (SELECT plats_id FROM lagerplatser WHERE platskod = 'A-01');
ROLLBACK;

-- Del 6: EXPLAIN PLAN före och efter ett index

-- 6a. Före: namn har inget index.
EXPLAIN PLAN FOR SELECT artikelnummer, min_antal FROM artiklar WHERE namn = 'Headset';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC'));

-- 6b. Skapa ett index på namn. Skriv själv, som i 03_index_vyer.sql:
CREATE INDEX ix_artiklar_namn ON artiklar(namn);    


-- 6c. Efter: samma EXPLAIN PLAN igen. Kopiera de två raderna från 6a:
EXPLAIN PLAN FOR SELECT artikelnummer, min_antal FROM artiklar WHERE namn = 'Headset';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC'));
-- 6d. Ta bort indexet, så att filen kan köras igen:
DROP INDEX ix_artiklar_namn;