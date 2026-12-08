SELECT stg.product.*, dbo.dimproduct.productkey,
       dbo.dimproduct.productname AS nazivudimenziji, dbo.dimproduct.color AS bojaudimenziji,
       dbo.dimproduct.datumod, dbo.dimproduct.datumdo, dbo.dimproduct.iscurrent
FROM stg.product LEFT JOIN dbo.dimproduct ON dbo.dimproduct.productid = stg.product.productid
ORDER BY stg.product.productid, dbo.dimproduct.datumod;

SELECT stg.customer.*, dbo.dimcustomer.customerkey,
       dbo.dimcustomer.customername AS nazivudimenziji
FROM stg.customer LEFT JOIN dbo.dimcustomer ON dbo.dimcustomer.customerid = stg.customer.customerid
ORDER BY stg.customer.customerid;

SELECT stg.salesterritory.*, dbo.dimsalesterritory.salesterritorykey,
       dbo.dimsalesterritory.territorygroup AS grupaudimenziji
FROM stg.salesterritory
LEFT JOIN dbo.dimsalesterritory ON dbo.dimsalesterritory.territoryid = stg.salesterritory.territoryid
ORDER BY stg.salesterritory.territoryid;
