BEGIN;
CREATE SCHEMA IF NOT EXISTS source_ct;
CREATE TABLE IF NOT EXISTS source_ct.control (
    id integer PRIMARY KEY, currentversion bigint, minvalidversion bigint, enabled boolean, generation bigint
);
CREATE TABLE IF NOT EXISTS source_ct.changes (
    sourcetable varchar(80), rowid integer, parentid integer, changeversion bigint,
    insertversion bigint, operation char(1), PRIMARY KEY (sourcetable, rowid, parentid)
);

ALTER TABLE etl.loadstate ADD COLUMN IF NOT EXISTS lastchangetrackingversion bigint;
ALTER TABLE etl.loadstate ADD COLUMN IF NOT EXISTS ctgeneration bigint;
ALTER TABLE etl.loadstate ADD COLUMN IF NOT EXISTS ctpendingversion bigint;
ALTER TABLE etl.loadstate ADD COLUMN IF NOT EXISTS ctfromversion bigint;
ALTER TABLE etl.loadstate ADD COLUMN IF NOT EXISTS ctdatum timestamp;
ALTER TABLE etl.loadstate ADD COLUMN IF NOT EXISTS ctdimensionsloaded boolean NOT NULL DEFAULT false;

CREATE TABLE IF NOT EXISTS etl.ctorders (salesorderid integer PRIMARY KEY);
CREATE TABLE IF NOT EXISTS etl.ctdates (fulldate date PRIMARY KEY);
CREATE TABLE IF NOT EXISTS etl.ctheaders (LIKE stg.salesorderheader INCLUDING ALL);
CREATE TABLE IF NOT EXISTS etl.ctdetails (LIKE stg.salesorderdetail INCLUDING ALL);
CREATE TABLE IF NOT EXISTS etl.ctchanges (
    sourcetable varchar(80), rowid integer, parentid integer, operation char(1),
    PRIMARY KEY (sourcetable, rowid, parentid)
);
CREATE TABLE IF NOT EXISTS etl.ctresult (
    id integer PRIMARY KEY CHECK (id = 1),
    fromversion bigint NOT NULL, toversion bigint NOT NULL,
    novestavke bigint NOT NULL, promijenjenestavke bigint NOT NULL,
    obrisanestavke bigint NOT NULL, obnovljeniagregati bigint NOT NULL,
    zavrseno timestamp NOT NULL DEFAULT localtimestamp
);

CREATE OR REPLACE FUNCTION etl.ct_currentversion(p_version bigint)
RETURNS bigint LANGUAGE plpgsql
AS $$
DECLARE
    v_current bigint;
    v_minimum bigint;
    v_enabled boolean;
    v_generation bigint;
BEGIN
    SELECT currentversion, minvalidversion, enabled, generation
    INTO STRICT v_current, v_minimum, v_enabled, v_generation
    FROM source_ct.control WHERE id = 1;
    IF NOT v_enabled THEN RAISE EXCEPTION 'CT je isključen. Ponovi zadatke 1b i 2b.'; END IF;
    IF v_generation IS DISTINCT FROM (SELECT ctgeneration FROM etl.loadstate WHERE processname = 'FactSales') THEN
        RAISE EXCEPTION 'Promijenjena je CT generacija. Ponovi zadatke 1b i 2b.';
    END IF;
    IF p_version IS NULL OR p_version < v_minimum OR p_version > v_current THEN
        RAISE EXCEPTION 'CT verzija nedostaje ili je zastarjela. Pokreni 02_1b_CT_PocetnoStanje.sql.';
    END IF;
    RETURN v_current;
END;
$$;

UPDATE etl.loadstate
SET lastchangetrackingversion = NULL, ctpendingversion = NULL,
    ctfromversion = NULL, ctdatum = NULL, ctdimensionsloaded = false,
    ctgeneration = (SELECT generation FROM source_ct.control WHERE id = 1)
WHERE processname = 'FactSales'
  AND (ctgeneration IS DISTINCT FROM (SELECT generation FROM source_ct.control WHERE id = 1)
       OR lastchangetrackingversion IS NULL OR lastchangetrackingversion <
       (SELECT minvalidversion FROM source_ct.control WHERE id = 1));
COMMIT;
