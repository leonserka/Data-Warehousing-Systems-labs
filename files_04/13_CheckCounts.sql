-- Zadatak 13. Provjera broja redaka staginga i dimenzija prije punjenja cinjenice.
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
