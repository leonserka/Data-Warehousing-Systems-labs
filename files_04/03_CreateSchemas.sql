-- Zadatak 3. Baza labdw, nakon pripreme izvora iz mape priprema.
BEGIN;
DO $$
BEGIN
    IF current_database() <> 'labdw' THEN
        RAISE EXCEPTION 'Lab 4 pokreni u zasebnoj bazi labdw.';
    END IF;
END;
$$;
CREATE SCHEMA IF NOT EXISTS dbo;
CREATE SCHEMA IF NOT EXISTS stg;
CREATE SCHEMA IF NOT EXISTS etl;
COMMIT;
