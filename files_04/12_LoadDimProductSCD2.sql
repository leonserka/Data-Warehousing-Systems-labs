-- Zadatak 12. Proizvodi, SCD tip 2.
CREATE OR REPLACE PROCEDURE etl.usp_loaddimproductscd2(p_datumpromjene timestamp)
LANGUAGE plpgsql
AS $$
DECLARE
    v_pocetno_punjenje boolean;
BEGIN
    IF p_datumpromjene IS NULL
       OR p_datumpromjene <= timestamp '1900-01-01'
       OR p_datumpromjene >= timestamp '9999-12-31' THEN
        RAISE EXCEPTION 'Datum promjene mora biti između 1900-01-01 i 9999-12-31.';
    END IF;

    LOCK TABLE stg.product IN SHARE MODE;
    LOCK TABLE dbo.dimproduct IN SHARE ROW EXCLUSIVE MODE;
    SELECT NOT EXISTS (SELECT 1 FROM dbo.dimproduct) INTO v_pocetno_punjenje;

    IF EXISTS (
        SELECT 1
        FROM stg.product
        JOIN dbo.dimproduct ON dbo.dimproduct.productid = stg.product.productid
        WHERE dbo.dimproduct.iscurrent
          AND (dbo.dimproduct.productnumber, dbo.dimproduct.productname, dbo.dimproduct.color,
               dbo.dimproduct.subcategoryname, dbo.dimproduct.categoryname)
              IS DISTINCT FROM
              (stg.product.productnumber, stg.product.productname, stg.product.color,
               stg.product.subcategoryname, stg.product.categoryname)
          AND p_datumpromjene <= dbo.dimproduct.datumod
    ) THEN
        RAISE EXCEPTION 'Datum promjene mora biti veći od DatumOd aktualne verzije.';
    END IF;

    UPDATE dbo.dimproduct
    SET datumdo = p_datumpromjene, iscurrent = false
    FROM stg.product
    WHERE dbo.dimproduct.productid = stg.product.productid
      AND dbo.dimproduct.iscurrent
      AND (dbo.dimproduct.productnumber, dbo.dimproduct.productname, dbo.dimproduct.color,
           dbo.dimproduct.subcategoryname, dbo.dimproduct.categoryname)
          IS DISTINCT FROM
          (stg.product.productnumber, stg.product.productname, stg.product.color,
           stg.product.subcategoryname, stg.product.categoryname);

    INSERT INTO dbo.dimproduct
        (productid, productnumber, productname, color, subcategoryname, categoryname,
         datumod, datumdo, iscurrent)
    SELECT stg.product.productid, stg.product.productnumber, stg.product.productname,
           stg.product.color, stg.product.subcategoryname, stg.product.categoryname,
           CASE WHEN v_pocetno_punjenje THEN timestamp '1900-01-01' ELSE p_datumpromjene END,
           timestamp '9999-12-31', true
    FROM stg.product
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.dimproduct
        WHERE dbo.dimproduct.productid = stg.product.productid AND dbo.dimproduct.iscurrent
    );
END;
$$;

CALL etl.usp_loaddimproductscd2(timestamp '2026-11-10');
