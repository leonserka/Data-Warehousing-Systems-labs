CREATE OR REPLACE PROCEDURE etl.usp_loadstaginginc()
LANGUAGE plpgsql
AS $$
DECLARE
    v_zadnji_id integer;
BEGIN
    SELECT lastsalesorderdetailid INTO STRICT v_zadnji_id
    FROM etl.loadstate WHERE processname = 'FactSales' FOR UPDATE;
    LOCK TABLE source_sales.salesorderdetail, source_sales.salesorderheader, source_sales.customer IN SHARE MODE;
    TRUNCATE stg.salesorderdetail, stg.salesorderheader;

    INSERT INTO stg.salesorderdetail
        (salesorderdetailid, salesorderid, productid, orderqty, linetotal)
    SELECT source_sales.salesorderdetail.salesorderdetailid,
           source_sales.salesorderdetail.salesorderid,
           source_sales.salesorderdetail.productid,
           source_sales.salesorderdetail.orderqty,
           source_sales.salesorderdetail.linetotal
    FROM source_sales.salesorderdetail
    JOIN source_sales.salesorderheader
        ON source_sales.salesorderheader.salesorderid = source_sales.salesorderdetail.salesorderid
    JOIN source_sales.customer ON source_sales.customer.customerid = source_sales.salesorderheader.customerid
    WHERE source_sales.salesorderdetail.salesorderdetailid > v_zadnji_id
      AND source_sales.customer.personid IS NOT NULL AND source_sales.customer.storeid IS NULL;

    INSERT INTO stg.salesorderheader (salesorderid, orderdate, customerid, territoryid)
    SELECT source_sales.salesorderheader.salesorderid, source_sales.salesorderheader.orderdate,
           source_sales.salesorderheader.customerid, source_sales.salesorderheader.territoryid
    FROM source_sales.salesorderheader
    WHERE EXISTS (
        SELECT 1 FROM stg.salesorderdetail
        WHERE stg.salesorderdetail.salesorderid = source_sales.salesorderheader.salesorderid
    );
END;
$$;

CALL etl.usp_loadstaginginc();

SELECT count(*) AS brojunesenihstavki, SUM(stg.salesorderdetail.orderqty) AS sumkolicina,
       SUM(stg.salesorderdetail.linetotal) AS sumiznos
FROM stg.salesorderdetail
JOIN stg.salesorderheader ON stg.salesorderheader.salesorderid = stg.salesorderdetail.salesorderid;
