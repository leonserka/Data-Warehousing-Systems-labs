WITH prodaja AS (
    SELECT dbo.dimproduct.productid, MAX(dbo.dimproduct.productname) AS povijesninaziv,
           SUM(dbo.factsales.orderqty) AS kolicina, SUM(dbo.factsales.salesamount) AS iznos
    FROM dbo.factsales
    JOIN dbo.dimproduct ON dbo.dimproduct.productkey = dbo.factsales.productkey
    GROUP BY dbo.dimproduct.productid
)
SELECT prodaja.productid, COALESCE(dbo.dimproduct.productname, prodaja.povijesninaziv) AS productname,
       prodaja.kolicina, prodaja.iznos
FROM prodaja
LEFT JOIN dbo.dimproduct ON dbo.dimproduct.productid = prodaja.productid AND dbo.dimproduct.iscurrent
ORDER BY prodaja.iznos DESC, prodaja.productid LIMIT 10;
