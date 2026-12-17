CREATE TABLE artiklar (
    artikel_id     NUMBER GENERATED ALWAYS AS IDENTITY,
    artikelnummer  VARCHAR2(20)   NOT NULL,
    namn           VARCHAR2(100)  NOT NULL,
    enhet          VARCHAR2(10)   NOT NULL,
    min_antal      NUMBER         DEFAULT 0 NOT NULL,
    CONSTRAINT pk_artiklar PRIMARY KEY (artikel_id),
    CONSTRAINT uq_artiklar_artikelnummer UNIQUE (artikelnummer),
    CONSTRAINT ck_artiklar_enhet CHECK (enhet IN ('st', 'kg', 'm', 'l')),
    CONSTRAINT ck_artiklar_min_antal CHECK (min_antal >= 0)
);

CREATE TABLE lagerplatser (
    plats_id     NUMBER GENERATED ALWAYS AS IDENTITY,
    platskod     VARCHAR2(20)   NOT NULL,
    zon          VARCHAR2(20)   NOT NULL,
    hylla        VARCHAR2(100)  NOT NULL,
    max_antal    NUMBER         DEFAULT 50 NOT NULL,
    CONSTRAINT pk_lagerplatser PRIMARY KEY (plats_id),
    CONSTRAINT uq_lagerplatser_platskod UNIQUE (platskod),
    CONSTRAINT ck_lagerplatser_max_antal CHECK (max_antal > 0)
);

CREATE TABLE saldon (
    artikel_id    NUMBER NOT NULL,
    plats_id      NUMBER   NOT NULL,
    antal         NUMBER DEFAULT 0 NOT NULL,
    CONSTRAINT pk_saldon PRIMARY KEY (artikel_id, plats_id ),
    CONSTRAINT ck_saldon_antal CHECK (antal >= 0),
    CONSTRAINT fk_saldon_artikel FOREIGN KEY (artikel_id) REFERENCES artiklar (artikel_id),
    CONSTRAINT fk_saldon_plats FOREIGN KEY (plats_id) REFERENCES lagerplatser (plats_id)
);

CREATE TABLE arenden (
    arende_id     NUMBER GENERATED ALWAYS AS IDENTITY, 
    beskrivning   VARCHAR2(1000),
    skapad_datum  DATE DEFAULT SYSDATE NOT NULL,
    titel         VARCHAR2(100) NOT NULL,
    status        VARCHAR2(20) DEFAULT 'ny' NOT NULL,
    artikel_id     NUMBER,
    CONSTRAINT ck_arenden_status CHECK (status IN ('ny', 'pågående', 'avslutad')),
    CONSTRAINT fk_arenden_artikel FOREIGN KEY (artikel_id) REFERENCES artiklar (artikel_id),
    CONSTRAINT pk_arende_id PRIMARY KEY (arende_id)
);