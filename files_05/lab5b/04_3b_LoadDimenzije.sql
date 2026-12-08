CREATE OR REPLACE PROCEDURE etl.usp_loaddimenzije()
LANGUAGE plpgsql
AS $$
DECLARE
    v_datum timestamp;
    v_loaded boolean;
    v_pending bigint;
BEGIN
    SELECT ctdatum, ctdimensionsloaded, ctpendingversion INTO STRICT v_datum, v_loaded, v_pending
    FROM etl.loadstate WHERE processname = 'FactSales' FOR UPDATE;
    IF v_pending IS NULL THEN RAISE EXCEPTION 'Najprije pripremi CT staging zadatkom 04_1b.'; END IF;
    IF v_loaded THEN RETURN; END IF;

    CALL etl.usp_loaddimcustomer();
    CALL etl.usp_loaddimsalesterritory();
    CALL etl.usp_loaddimproductscd2(v_datum);

    IF EXISTS (
        SELECT 1 FROM dbo.dimproduct
        JOIN etl.ctchanges ON etl.ctchanges.sourcetable = 'production.product'
            AND etl.ctchanges.rowid = dbo.dimproduct.productid AND etl.ctchanges.operation = 'D'
        WHERE dbo.dimproduct.iscurrent AND v_datum <= dbo.dimproduct.datumod
    ) THEN RAISE EXCEPTION 'Datum brisanja mora biti nakon DatumOd aktualnog proizvoda.'; END IF;
    UPDATE dbo.dimproduct SET datumdo = v_datum, iscurrent = false
    FROM etl.ctchanges
    WHERE etl.ctchanges.sourcetable = 'production.product' AND etl.ctchanges.operation = 'D'
      AND dbo.dimproduct.productid = etl.ctchanges.rowid AND dbo.dimproduct.iscurrent;

    UPDATE etl.loadstate SET ctdimensionsloaded = true WHERE processname = 'FactSales';
END;
$$;

CALL etl.usp_loaddimenzije();
