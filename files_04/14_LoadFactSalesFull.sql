-- Zadatak 14. Full load agregirane prodaje i kontrolne tocke.
CREATE OR REPLACE PROCEDURE etl.usp_loadfactsalesfull()
LANGUAGE plpgsql
AS $$
DECLARE
    v_broj_stavki bigint;
    v_broj_povezanih bigint;
BEGIN
    LOCK TABLE stg.salesorderheader, stg.salesorderdetail IN SHARE MODE;
    LOCK TABLE dbo.dimcustomer, dbo.dimdate, dbo.dimproduct, dbo.dimsalesterritory IN SHARE MODE;
    LOCK TABLE dbo.factsales, etl.loadstate IN EXCLUSIVE MODE;

    SELECT count(*) INTO v_broj_stavki FROM stg.salesorderdetail;
    IF v_broj_stavki = 0 THEN
        RAISE EXCEPTION 'Staging stg.SalesOrderDetail je prazan. Prvo učitaj staging.';
    END IF;

    SELECT count(*) INTO v_broj_povezanih
    FROM stg.salesorderdetail
    JOIN stg.salesorderheader ON stg.salesorderheader.salesorderid = stg.salesorderdetail.salesorderid
    JOIN dbo.dimdate ON dbo.dimdate.fulldate = stg.salesorderheader.orderdate::date
    JOIN dbo.dimcustomer ON dbo.dimcustomer.customerid = stg.salesorderheader.customerid
    JOIN dbo.dimsalesterritory
        ON dbo.dimsalesterritory.territoryid = COALESCE(stg.salesorderheader.territoryid, 0)
    JOIN dbo.dimproduct
        ON dbo.dimproduct.productid = stg.salesorderdetail.productid
       AND stg.salesorderheader.orderdate >= dbo.dimproduct.datumod
       AND stg.salesorderheader.orderdate < dbo.dimproduct.datumdo;

    IF v_broj_povezanih <> v_broj_stavki THEN
        RAISE EXCEPTION 'Stavke bez točne dimenzijske veze. Staging %, povezano %.',
            v_broj_stavki, v_broj_povezanih;
    END IF;

    DELETE FROM dbo.factsales;

    INSERT INTO dbo.factsales
        (orderdatekey, customerkey, productkey, salesterritorykey, orderqty, salesamount)
    SELECT dbo.dimdate.datekey, dbo.dimcustomer.customerkey,
           dbo.dimproduct.productkey, dbo.dimsalesterritory.salesterritorykey,
           SUM(stg.salesorderdetail.orderqty::bigint), SUM(stg.salesorderdetail.linetotal)
    FROM stg.salesorderdetail
    JOIN stg.salesorderheader ON stg.salesorderheader.salesorderid = stg.salesorderdetail.salesorderid
    JOIN dbo.dimdate ON dbo.dimdate.fulldate = stg.salesorderheader.orderdate::date
    JOIN dbo.dimcustomer ON dbo.dimcustomer.customerid = stg.salesorderheader.customerid
    JOIN dbo.dimsalesterritory
        ON dbo.dimsalesterritory.territoryid = COALESCE(stg.salesorderheader.territoryid, 0)
    JOIN dbo.dimproduct
        ON dbo.dimproduct.productid = stg.salesorderdetail.productid
       AND stg.salesorderheader.orderdate >= dbo.dimproduct.datumod
       AND stg.salesorderheader.orderdate < dbo.dimproduct.datumdo
    GROUP BY dbo.dimdate.datekey, dbo.dimcustomer.customerkey,
             dbo.dimproduct.productkey, dbo.dimsalesterritory.salesterritorykey;

    INSERT INTO etl.loadstate (processname, lastsalesorderdetailid)
    SELECT 'FactSales', MAX(salesorderdetailid) FROM stg.salesorderdetail
    ON CONFLICT (processname) DO UPDATE
        SET lastsalesorderdetailid = EXCLUDED.lastsalesorderdetailid;
END;
$$;

CALL etl.usp_loadfactsalesfull();
