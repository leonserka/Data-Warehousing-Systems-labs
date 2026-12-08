DO $$
DECLARE
    v_version bigint;
    v_enabled boolean;
    v_datum timestamp := clock_timestamp()::timestamp;
BEGIN
    PERFORM 1 FROM etl.loadstate WHERE processname = 'FactSales' FOR UPDATE;
    LOCK TABLE source_ct.control, source_ct.changes,
        source_production.product, source_production.productsubcategory, source_production.productcategory,
        source_person.person, source_sales.customer, source_sales.salesterritory,
        source_sales.salesorderheader, source_sales.salesorderdetail IN SHARE MODE;
    SELECT currentversion, enabled INTO STRICT v_version, v_enabled FROM source_ct.control WHERE id = 1;
    IF NOT v_enabled THEN RAISE EXCEPTION 'Prvo uključi CT zadatkom 1b.'; END IF;

    CALL etl.usp_loadstaging();
    CALL etl.usp_loaddimdate();
    CALL etl.usp_loaddimcustomer();
    CALL etl.usp_loaddimsalesterritory();
    CALL etl.usp_loaddimproductscd2(v_datum);
    CALL etl.usp_loadfactsalesfull();

    UPDATE etl.loadstate
    SET lastchangetrackingversion = v_version, ctpendingversion = NULL,
        ctfromversion = NULL, ctdatum = NULL, ctdimensionsloaded = false
    WHERE processname = 'FactSales';
    TRUNCATE etl.ctorders, etl.ctdates, etl.ctheaders, etl.ctdetails, etl.ctchanges, etl.ctresult;
END;
$$;
SELECT * FROM etl.loadstate WHERE processname = 'FactSales';
