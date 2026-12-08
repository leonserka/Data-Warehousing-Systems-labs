CREATE OR REPLACE PROCEDURE etl.usp_loadfactsalesct()
LANGUAGE plpgsql
AS $$
DECLARE
    v_from bigint;
    v_to bigint;
    v_stavke bigint;
    v_povezano bigint;
    v_agregati bigint;
BEGIN
    SELECT ctfromversion, ctpendingversion INTO STRICT v_from, v_to
    FROM etl.loadstate WHERE processname = 'FactSales' FOR UPDATE;
    IF v_to IS NULL THEN RAISE EXCEPTION 'Najprije pripremi CT staging zadatkom 04_1b.'; END IF;
    PERFORM etl.ct_currentversion(v_from);
    CALL etl.usp_loaddimenzije();
    LOCK TABLE stg.salesorderheader, stg.salesorderdetail IN EXCLUSIVE MODE;
    LOCK TABLE dbo.factsales IN EXCLUSIVE MODE;

    DELETE FROM stg.salesorderdetail USING etl.ctorders
    WHERE stg.salesorderdetail.salesorderid = etl.ctorders.salesorderid;
    DELETE FROM stg.salesorderheader USING etl.ctorders
    WHERE stg.salesorderheader.salesorderid = etl.ctorders.salesorderid;
    INSERT INTO stg.salesorderheader (salesorderid, orderdate, customerid, territoryid)
    SELECT salesorderid, orderdate, customerid, territoryid FROM etl.ctheaders;
    INSERT INTO stg.salesorderdetail (salesorderdetailid, salesorderid, productid, orderqty, linetotal)
    SELECT salesorderdetailid, salesorderid, productid, orderqty, linetotal FROM etl.ctdetails;

    INSERT INTO dbo.dimdate (fulldate, calendaryear, calendarquarter, monthnumber, dayofmonth)
    SELECT fulldate, extract(year FROM fulldate)::smallint, extract(quarter FROM fulldate)::smallint,
           extract(month FROM fulldate)::smallint, extract(day FROM fulldate)::smallint
    FROM etl.ctdates
    WHERE NOT EXISTS (SELECT 1 FROM dbo.dimdate WHERE dbo.dimdate.fulldate = etl.ctdates.fulldate)
    ORDER BY fulldate ON CONFLICT (fulldate) DO NOTHING;

    SELECT count(*) INTO v_stavke FROM stg.salesorderdetail
    JOIN stg.salesorderheader ON stg.salesorderheader.salesorderid = stg.salesorderdetail.salesorderid
    JOIN etl.ctdates ON etl.ctdates.fulldate = stg.salesorderheader.orderdate::date;

    SELECT count(*) INTO v_povezano FROM stg.salesorderdetail
    JOIN stg.salesorderheader ON stg.salesorderheader.salesorderid = stg.salesorderdetail.salesorderid
    JOIN etl.ctdates ON etl.ctdates.fulldate = stg.salesorderheader.orderdate::date
    JOIN dbo.dimcustomer ON dbo.dimcustomer.customerid = stg.salesorderheader.customerid
    JOIN dbo.dimsalesterritory ON dbo.dimsalesterritory.territoryid = COALESCE(stg.salesorderheader.territoryid, 0)
    JOIN dbo.dimproduct ON dbo.dimproduct.productid = stg.salesorderdetail.productid
        AND stg.salesorderheader.orderdate >= dbo.dimproduct.datumod
        AND stg.salesorderheader.orderdate < dbo.dimproduct.datumdo;
    IF v_stavke <> v_povezano THEN
        RAISE EXCEPTION 'Nedostaje dimenzijska ili vremenska veza. Stavke %, povezano %.', v_stavke, v_povezano;
    END IF;

    DELETE FROM dbo.factsales USING dbo.dimdate, etl.ctdates
    WHERE dbo.dimdate.datekey = dbo.factsales.orderdatekey AND etl.ctdates.fulldate = dbo.dimdate.fulldate;

    INSERT INTO dbo.factsales (orderdatekey, customerkey, productkey, salesterritorykey, orderqty, salesamount)
    SELECT dbo.dimdate.datekey, dbo.dimcustomer.customerkey,
           dbo.dimproduct.productkey, dbo.dimsalesterritory.salesterritorykey,
           SUM(stg.salesorderdetail.orderqty::bigint), SUM(stg.salesorderdetail.linetotal)
    FROM stg.salesorderdetail
    JOIN stg.salesorderheader ON stg.salesorderheader.salesorderid = stg.salesorderdetail.salesorderid
    JOIN etl.ctdates ON etl.ctdates.fulldate = stg.salesorderheader.orderdate::date
    JOIN dbo.dimdate ON dbo.dimdate.fulldate = etl.ctdates.fulldate
    JOIN dbo.dimcustomer ON dbo.dimcustomer.customerid = stg.salesorderheader.customerid
    JOIN dbo.dimsalesterritory ON dbo.dimsalesterritory.territoryid = COALESCE(stg.salesorderheader.territoryid, 0)
    JOIN dbo.dimproduct ON dbo.dimproduct.productid = stg.salesorderdetail.productid
        AND stg.salesorderheader.orderdate >= dbo.dimproduct.datumod
        AND stg.salesorderheader.orderdate < dbo.dimproduct.datumdo
    GROUP BY dbo.dimdate.datekey, dbo.dimcustomer.customerkey,
             dbo.dimproduct.productkey, dbo.dimsalesterritory.salesterritorykey;
    GET DIAGNOSTICS v_agregati = ROW_COUNT;

    INSERT INTO etl.ctresult (id, fromversion, toversion, novestavke, promijenjenestavke, obrisanestavke, obnovljeniagregati)
    SELECT 1, v_from, v_to,
           count(*) FILTER (WHERE operation = 'I'), count(*) FILTER (WHERE operation = 'U'),
           count(*) FILTER (WHERE operation = 'D'), v_agregati
    FROM etl.ctchanges WHERE sourcetable = 'sales.salesorderdetail'
    ON CONFLICT (id) DO UPDATE
        SET fromversion = EXCLUDED.fromversion, toversion = EXCLUDED.toversion,
            novestavke = EXCLUDED.novestavke, promijenjenestavke = EXCLUDED.promijenjenestavke,
            obrisanestavke = EXCLUDED.obrisanestavke, obnovljeniagregati = EXCLUDED.obnovljeniagregati,
            zavrseno = localtimestamp;

    UPDATE etl.loadstate
    SET lastchangetrackingversion = v_to,
        lastsalesorderdetailid = GREATEST(lastsalesorderdetailid,
            COALESCE((SELECT MAX(salesorderdetailid) FROM stg.salesorderdetail), 0)),
        ctpendingversion = NULL, ctfromversion = NULL, ctdatum = NULL, ctdimensionsloaded = false
    WHERE processname = 'FactSales';
    TRUNCATE etl.ctchanges, etl.ctorders, etl.ctdates, etl.ctheaders, etl.ctdetails;
END;
$$;

CALL etl.usp_loadfactsalesct();
SELECT * FROM etl.ctresult;
