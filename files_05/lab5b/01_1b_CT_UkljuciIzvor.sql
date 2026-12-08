BEGIN;
DO $$
BEGIN
    IF current_database() <> 'adventureworks2019' THEN
        RAISE EXCEPTION 'Skripta 01_1b traži bazu adventureworks2019. Trenutna baza: %.', current_database();
    END IF;
END;
$$;

CREATE SCHEMA IF NOT EXISTS ct;
CREATE TABLE IF NOT EXISTS ct.control (
    id integer PRIMARY KEY CHECK (id = 1),
    currentversion bigint NOT NULL DEFAULT 0,
    minvalidversion bigint NOT NULL DEFAULT 0,
    enabled boolean NOT NULL DEFAULT false,
    generation bigint NOT NULL DEFAULT 0
);
INSERT INTO ct.control (id) VALUES (1) ON CONFLICT DO NOTHING;
CREATE TABLE IF NOT EXISTS ct.changes (
    sourcetable varchar(80) NOT NULL,
    rowid integer NOT NULL,
    parentid integer NOT NULL DEFAULT 0,
    changeversion bigint NOT NULL,
    insertversion bigint,
    operation char(1) NOT NULL CHECK (operation IN ('I','U','D')),
    PRIMARY KEY (sourcetable, rowid, parentid)
);
CREATE INDEX IF NOT EXISTS ct_changes_version ON ct.changes(changeversion);

DO $$
BEGIN
    IF NOT (SELECT enabled FROM ct.control WHERE id = 1 FOR UPDATE) THEN
        TRUNCATE ct.changes;
        UPDATE ct.control SET enabled = true, minvalidversion = currentversion,
                              generation = generation + 1 WHERE id = 1;
    END IF;
END;
$$;

CREATE OR REPLACE FUNCTION ct.log_change(p_table text, p_id integer, p_parent integer, p_operation char)
RETURNS void LANGUAGE plpgsql
AS $$
DECLARE v_version bigint;
BEGIN
    UPDATE ct.control SET currentversion = currentversion + 1
    WHERE id = 1 AND enabled RETURNING currentversion INTO v_version;
    IF v_version IS NULL THEN RETURN; END IF;

    INSERT INTO ct.changes (sourcetable, rowid, parentid, changeversion, insertversion, operation)
    VALUES (p_table, p_id, p_parent, v_version,
            CASE WHEN p_operation = 'I' THEN v_version END, p_operation)
    ON CONFLICT (sourcetable, rowid, parentid) DO UPDATE
        SET changeversion = EXCLUDED.changeversion,
            insertversion = CASE WHEN EXCLUDED.operation = 'I' THEN EXCLUDED.insertversion
                                 ELSE ct.changes.insertversion END,
            operation = EXCLUDED.operation;
END;
$$;

CREATE OR REPLACE FUNCTION ct.track_changes()
RETURNS trigger LANGUAGE plpgsql
AS $$
DECLARE
    v_table text := TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME;
    v_old_id integer;
    v_new_id integer;
    v_old_parent integer := 0;
    v_new_parent integer := 0;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        v_old_id := (to_jsonb(OLD) ->> TG_ARGV[0])::integer;
        IF TG_NARGS > 1 THEN v_old_parent := (to_jsonb(OLD) ->> TG_ARGV[1])::integer; END IF;
    END IF;
    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        v_new_id := (to_jsonb(NEW) ->> TG_ARGV[0])::integer;
        IF TG_NARGS > 1 THEN v_new_parent := (to_jsonb(NEW) ->> TG_ARGV[1])::integer; END IF;
    END IF;
    IF TG_OP = 'DELETE' THEN
        PERFORM ct.log_change(v_table, v_old_id, v_old_parent, 'D');
    ELSIF TG_OP = 'INSERT' THEN
        PERFORM ct.log_change(v_table, v_new_id, v_new_parent, 'I');
    ELSIF (v_old_id, v_old_parent) IS DISTINCT FROM (v_new_id, v_new_parent) THEN
        PERFORM ct.log_change(v_table, v_old_id, v_old_parent, 'D');
        PERFORM ct.log_change(v_table, v_new_id, v_new_parent, 'I');
    ELSE
        PERFORM ct.log_change(v_table, v_new_id, v_new_parent, 'U');
    END IF;
    RETURN NULL;
END;
$$;

CREATE OR REPLACE TRIGGER lab5_ct AFTER INSERT OR UPDATE OR DELETE ON sales.salesorderheader
FOR EACH ROW EXECUTE FUNCTION ct.track_changes('salesorderid');
CREATE OR REPLACE TRIGGER lab5_ct AFTER INSERT OR UPDATE OR DELETE ON sales.salesorderdetail
FOR EACH ROW EXECUTE FUNCTION ct.track_changes('salesorderdetailid', 'salesorderid');
CREATE OR REPLACE TRIGGER lab5_ct AFTER INSERT OR UPDATE OR DELETE ON sales.salesterritory
FOR EACH ROW EXECUTE FUNCTION ct.track_changes('territoryid');
CREATE OR REPLACE TRIGGER lab5_ct AFTER INSERT OR UPDATE OR DELETE ON sales.customer
FOR EACH ROW EXECUTE FUNCTION ct.track_changes('customerid');
CREATE OR REPLACE TRIGGER lab5_ct AFTER INSERT OR UPDATE OR DELETE ON person.person
FOR EACH ROW EXECUTE FUNCTION ct.track_changes('businessentityid');
CREATE OR REPLACE TRIGGER lab5_ct AFTER INSERT OR UPDATE OR DELETE ON production.product
FOR EACH ROW EXECUTE FUNCTION ct.track_changes('productid');
ALTER TABLE sales.salesorderheader ENABLE TRIGGER lab5_ct;
ALTER TABLE sales.salesorderdetail ENABLE TRIGGER lab5_ct;
ALTER TABLE sales.salesterritory ENABLE TRIGGER lab5_ct;
ALTER TABLE sales.customer ENABLE TRIGGER lab5_ct;
ALTER TABLE person.person ENABLE TRIGGER lab5_ct;
ALTER TABLE production.product ENABLE TRIGGER lab5_ct;
GRANT USAGE ON SCHEMA ct TO lab4_source_reader;
GRANT SELECT ON ct.control, ct.changes TO lab4_source_reader;
COMMIT;

SELECT current_database() AS baza, enabled AS ct_ukljucen, currentversion AS ct_verzija
FROM ct.control WHERE id = 1;
