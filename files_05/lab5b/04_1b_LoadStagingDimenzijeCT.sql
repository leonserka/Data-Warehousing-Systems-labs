CREATE OR REPLACE PROCEDURE etl.usp_loadstagingdimenziject(p_datumpromjene timestamp DEFAULT NULL)
LANGUAGE plpgsql
AS $$
DECLARE
    v_zadnja bigint;
    v_nova bigint;
    v_pending bigint;
    v_datum timestamp;
BEGIN
    SELECT lastchangetrackingversion, ctpendingversion INTO STRICT v_zadnja, v_pending
    FROM etl.loadstate WHERE processname = 'FactSales' FOR UPDATE;
    IF v_pending IS NOT NULL THEN
        RAISE NOTICE 'CT serija % već je pripremljena. Nastavi punjenje dimenzija i činjenice.', v_pending;
        RETURN;
    END IF;
    LOCK TABLE source_ct.control, source_ct.changes,
        source_production.product, source_production.productsubcategory, source_production.productcategory,
        source_person.person, source_sales.customer, source_sales.salesterritory,
        source_sales.salesorderheader, source_sales.salesorderdetail IN SHARE MODE;
    v_nova := etl.ct_currentversion(v_zadnja);
    v_datum := COALESCE(p_datumpromjene, clock_timestamp()::timestamp);

    TRUNCATE etl.ctchanges, etl.ctorders, etl.ctdates, etl.ctheaders, etl.ctdetails;
    INSERT INTO etl.ctchanges (sourcetable, rowid, parentid, operation)
    SELECT sourcetable, rowid, parentid,
           CASE WHEN operation = 'D' THEN 'D'
                WHEN insertversion > v_zadnja THEN 'I' ELSE 'U' END
    FROM source_ct.changes
    WHERE changeversion > v_zadnja AND changeversion <= v_nova;

    TRUNCATE stg.product, stg.customer, stg.salesterritory;
    INSERT INTO stg.product
        (productid, productnumber, productname, color, subcategoryname, categoryname)
    SELECT source_production.product.productid, source_production.product.productnumber,
           source_production.product.name, COALESCE(source_production.product.color, 'Nije navedeno'),
           COALESCE(source_production.productsubcategory.name, 'Nije navedeno'),
           COALESCE(source_production.productcategory.name, 'Nije navedeno')
    FROM source_production.product
    JOIN etl.ctchanges ON etl.ctchanges.sourcetable = 'production.product'
        AND etl.ctchanges.rowid = source_production.product.productid AND etl.ctchanges.operation IN ('I','U')
    LEFT JOIN source_production.productsubcategory
        ON source_production.productsubcategory.productsubcategoryid = source_production.product.productsubcategoryid
    LEFT JOIN source_production.productcategory
        ON source_production.productcategory.productcategoryid = source_production.productsubcategory.productcategoryid;

    WITH kupci AS (
        SELECT rowid AS customerid FROM etl.ctchanges
        WHERE sourcetable = 'sales.customer' AND operation IN ('I','U')
        UNION
        SELECT source_sales.customer.customerid FROM source_sales.customer
        JOIN etl.ctchanges ON etl.ctchanges.sourcetable = 'person.person'
            AND etl.ctchanges.rowid = source_sales.customer.personid AND etl.ctchanges.operation IN ('I','U')
    )
    INSERT INTO stg.customer (customerid, customername, customertype, demographics)
    SELECT source_sales.customer.customerid,
           concat_ws(' ', source_person.person.firstname, source_person.person.lastname),
           'Individual', source_person.person.demographics
    FROM source_sales.customer
    JOIN kupci ON kupci.customerid = source_sales.customer.customerid
    JOIN source_person.person ON source_person.person.businessentityid = source_sales.customer.personid
    WHERE source_sales.customer.personid IS NOT NULL AND source_sales.customer.storeid IS NULL;

    INSERT INTO stg.salesterritory (territoryid, territoryname, countryregioncode, territorygroup)
    SELECT source_sales.salesterritory.territoryid, source_sales.salesterritory.name,
           source_sales.salesterritory.countryregioncode, source_sales.salesterritory.territorygroup
    FROM source_sales.salesterritory
    JOIN etl.ctchanges ON etl.ctchanges.sourcetable = 'sales.salesterritory'
        AND etl.ctchanges.rowid = source_sales.salesterritory.territoryid AND etl.ctchanges.operation IN ('I','U');

    INSERT INTO etl.ctorders (salesorderid)
    SELECT rowid FROM etl.ctchanges WHERE sourcetable = 'sales.salesorderheader'
    UNION
    SELECT parentid FROM etl.ctchanges WHERE sourcetable = 'sales.salesorderdetail'
    UNION
    SELECT stg.salesorderdetail.salesorderid
    FROM stg.salesorderdetail
    JOIN stg.salesorderheader ON stg.salesorderheader.salesorderid = stg.salesorderdetail.salesorderid
    JOIN etl.ctchanges ON etl.ctchanges.sourcetable = 'production.product'
        AND etl.ctchanges.rowid = stg.salesorderdetail.productid
    WHERE stg.salesorderheader.orderdate >= v_datum
    UNION
    SELECT stg.salesorderheader.salesorderid FROM stg.salesorderheader
    WHERE stg.salesorderheader.customerid IN (
        SELECT rowid FROM etl.ctchanges WHERE sourcetable = 'sales.customer'
        UNION SELECT customerid FROM stg.customer
    )
    UNION
    SELECT source_sales.salesorderheader.salesorderid FROM source_sales.salesorderheader
    WHERE source_sales.salesorderheader.customerid IN (
        SELECT rowid FROM etl.ctchanges WHERE sourcetable = 'sales.customer'
        UNION SELECT customerid FROM stg.customer
    );

    INSERT INTO etl.ctheaders (salesorderid, orderdate, customerid, territoryid)
    SELECT source_sales.salesorderheader.salesorderid, source_sales.salesorderheader.orderdate,
           source_sales.salesorderheader.customerid, source_sales.salesorderheader.territoryid
    FROM source_sales.salesorderheader
    JOIN etl.ctorders ON etl.ctorders.salesorderid = source_sales.salesorderheader.salesorderid
    JOIN source_sales.customer ON source_sales.customer.customerid = source_sales.salesorderheader.customerid
    WHERE source_sales.customer.personid IS NOT NULL AND source_sales.customer.storeid IS NULL;

    INSERT INTO etl.ctdetails (salesorderdetailid, salesorderid, productid, orderqty, linetotal)
    SELECT source_sales.salesorderdetail.salesorderdetailid, source_sales.salesorderdetail.salesorderid,
           source_sales.salesorderdetail.productid, source_sales.salesorderdetail.orderqty,
           source_sales.salesorderdetail.linetotal
    FROM source_sales.salesorderdetail
    JOIN etl.ctheaders ON etl.ctheaders.salesorderid = source_sales.salesorderdetail.salesorderid;

    INSERT INTO etl.ctdates (fulldate)
    SELECT stg.salesorderheader.orderdate::date FROM stg.salesorderheader
    JOIN etl.ctorders ON etl.ctorders.salesorderid = stg.salesorderheader.salesorderid
    UNION SELECT orderdate::date FROM etl.ctheaders;

    UPDATE etl.loadstate
    SET ctpendingversion = v_nova, ctfromversion = v_zadnja, ctdatum = v_datum, ctdimensionsloaded = false
    WHERE processname = 'FactSales';
END;
$$;

CALL etl.usp_loadstagingdimenziject();
SELECT * FROM etl.loadstate WHERE processname = 'FactSales';
