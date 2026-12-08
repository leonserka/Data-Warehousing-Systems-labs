-- Zavrsni dio zadatka 14. Svih pet provjera nakon punjenja cinjenice.
-- 1. Broj redaka u stagingu i dimenzijama.
SELECT 'stg.Product' AS tablica, count(*) AS brojredaka FROM stg.product
UNION ALL SELECT 'stg.Customer', count(*) FROM stg.customer
UNION ALL SELECT 'stg.SalesTerritory', count(*) FROM stg.salesterritory
UNION ALL SELECT 'stg.SalesOrderHeader', count(*) FROM stg.salesorderheader
UNION ALL SELECT 'stg.SalesOrderDetail', count(*) FROM stg.salesorderdetail
UNION ALL SELECT 'DimDate', count(*) FROM dbo.dimdate
UNION ALL SELECT 'DimCustomer', count(*) FROM dbo.dimcustomer
UNION ALL SELECT 'DimProduct sve verzije', count(*) FROM dbo.dimproduct
UNION ALL SELECT 'DimProduct aktualne verzije', count(*) FROM dbo.dimproduct WHERE iscurrent
UNION ALL SELECT 'DimSalesTerritory', count(*) FROM dbo.dimsalesterritory;

-- 1a. Broj redaka u činjenici.
SELECT 'FactSales' AS tablica, count(*) AS brojredaka FROM dbo.factsales;

-- 2. Zbrojevi moraju biti jednaki.
SELECT 'Staging' AS razina, SUM(orderqty::bigint) AS ukupnakolicina, SUM(linetotal) AS ukupniiznos
FROM stg.salesorderdetail
UNION ALL
SELECT 'FactSales', SUM(orderqty), SUM(salesamount) FROM dbo.factsales;

-- 3. Primjer agregirane prodaje.
SELECT dbo.dimdate.fulldate, dbo.dimcustomer.customerid, dbo.dimcustomer.customername,
       dbo.dimproduct.productid, dbo.dimproduct.productname, dbo.dimproduct.color,
       dbo.dimsalesterritory.territoryname, dbo.factsales.orderqty, dbo.factsales.salesamount
FROM dbo.factsales
JOIN dbo.dimdate ON dbo.dimdate.datekey = dbo.factsales.orderdatekey
JOIN dbo.dimcustomer ON dbo.dimcustomer.customerkey = dbo.factsales.customerkey
JOIN dbo.dimproduct ON dbo.dimproduct.productkey = dbo.factsales.productkey
JOIN dbo.dimsalesterritory ON dbo.dimsalesterritory.salesterritorykey = dbo.factsales.salesterritorykey
ORDER BY dbo.dimdate.fulldate, dbo.dimcustomer.customerid,
         dbo.dimproduct.productid, dbo.dimsalesterritory.salesterritorykey
LIMIT 30;

-- 4. Kontrolna točka mora odgovarati najvećem staging ID-u.
SELECT processname, lastsalesorderdetailid,
       (SELECT MAX(salesorderdetailid) FROM stg.salesorderdetail) AS najveciidstaginga
FROM etl.loadstate WHERE processname = 'FactSales';

-- 5. Usporedba skladišta s individualnom prodajom u izvoru.
-- Očekivano 0 redaka. CTE nazivi opisuju sadržaj, bez kratkih aliasa tablica.
WITH prodaja AS (
    SELECT dbo.dimdate.fulldate AS datum, dbo.dimcustomer.customerid,
           dbo.dimproduct.productid, dbo.dimsalesterritory.territoryid,
           dbo.factsales.orderqty AS kolicina, dbo.factsales.salesamount AS iznos,
           true AS izskladista
    FROM dbo.factsales
    JOIN dbo.dimdate ON dbo.dimdate.datekey = dbo.factsales.orderdatekey
    JOIN dbo.dimcustomer ON dbo.dimcustomer.customerkey = dbo.factsales.customerkey
    JOIN dbo.dimproduct ON dbo.dimproduct.productkey = dbo.factsales.productkey
    JOIN dbo.dimsalesterritory ON dbo.dimsalesterritory.salesterritorykey = dbo.factsales.salesterritorykey
    UNION ALL
    SELECT source_sales.salesorderheader.orderdate::date,
           source_sales.salesorderheader.customerid, source_sales.salesorderdetail.productid,
           COALESCE(source_sales.salesorderheader.territoryid, 0),
           source_sales.salesorderdetail.orderqty::bigint, source_sales.salesorderdetail.linetotal,
           false
    FROM source_sales.salesorderdetail
    JOIN source_sales.salesorderheader
        ON source_sales.salesorderheader.salesorderid = source_sales.salesorderdetail.salesorderid
    JOIN source_sales.customer ON source_sales.customer.customerid = source_sales.salesorderheader.customerid
    WHERE source_sales.customer.personid IS NOT NULL AND source_sales.customer.storeid IS NULL
), usporedba AS (
    SELECT datum, customerid, productid, territoryid,
           count(*) FILTER (WHERE izskladista) AS redakaskladiste,
           count(*) FILTER (WHERE NOT izskladista) AS redakaizvor,
           COALESCE(SUM(kolicina) FILTER (WHERE izskladista), 0) AS kolicinaskladiste,
           COALESCE(SUM(kolicina) FILTER (WHERE NOT izskladista), 0) AS kolicinaizvor,
           COALESCE(SUM(iznos) FILTER (WHERE izskladista), 0) AS iznosskladiste,
           COALESCE(SUM(iznos) FILTER (WHERE NOT izskladista), 0) AS iznosizvor
    FROM prodaja
    GROUP BY datum, customerid, productid, territoryid
)
SELECT * FROM usporedba
WHERE redakaskladiste = 0 OR redakaizvor = 0
   OR kolicinaskladiste <> kolicinaizvor OR iznosskladiste <> iznosizvor
ORDER BY datum, customerid, productid, territoryid;
