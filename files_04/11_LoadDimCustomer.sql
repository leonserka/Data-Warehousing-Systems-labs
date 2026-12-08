-- Zadatak 11. Kupci, SCD tip 1, ukljucujuci XML.
CREATE OR REPLACE PROCEDURE etl.usp_loaddimcustomer()
LANGUAGE plpgsql
AS $$
BEGIN
    LOCK TABLE stg.customer IN SHARE MODE;
    LOCK TABLE dbo.dimcustomer IN SHARE ROW EXCLUSIVE MODE;

    INSERT INTO dbo.dimcustomer (customerid, customername, customertype, demographics)
    SELECT customerid, customername, customertype, demographics
    FROM stg.customer
    ON CONFLICT (customerid) DO UPDATE
        SET customername = EXCLUDED.customername,
            customertype = EXCLUDED.customertype,
            demographics = EXCLUDED.demographics;
END;
$$;

CALL etl.usp_loaddimcustomer();
