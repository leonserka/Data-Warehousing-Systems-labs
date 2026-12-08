BEGIN;
DO $$
BEGIN
    IF current_database() <> 'labdw' THEN
        RAISE EXCEPTION 'Ovu datoteku pokreni u labdw.';
    END IF;
END;
$$;
CREATE TABLE IF NOT EXISTS etl.lab5a_pocetnostanje (
    id integer PRIMARY KEY CHECK (id = 1),
    spremljeno timestamp NOT NULL DEFAULT localtimestamp,
    lastsalesorderdetailid integer NOT NULL
);
CREATE TABLE IF NOT EXISTS etl.lab5a_prodajaprije (
    datum date PRIMARY KEY, kolicina numeric NOT NULL, iznos numeric NOT NULL
);
ALTER TABLE etl.lab5a_pocetnostanje ADD COLUMN IF NOT EXISTS prodajaspremljena boolean NOT NULL DEFAULT false;
COMMIT;
