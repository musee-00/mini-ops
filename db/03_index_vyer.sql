CREATE INDEX ix_saldon_plats_id ON saldon (plats_id);
CREATE INDEX ix_arenden_artikel_id ON arenden (artikel_id);
CREATE INDEX ix_arenden_status ON arenden (status);


CREATE OR REPLACE VIEW v_lagerstatus AS
SELECT a.artikelnummer,
       a.namn,
       a.enhet,
       a.min_antal,
       NVL(SUM(s.antal), 0) AS saldo,
       CASE WHEN NVL(SUM(s.antal), 0) < a.min_antal THEN 'beställ' ELSE 'ok' END AS status
FROM artiklar a
LEFT JOIN saldon s ON s.artikel_id = a.artikel_id
GROUP BY a.artikelnummer, a.namn, a.enhet, a.min_antal;