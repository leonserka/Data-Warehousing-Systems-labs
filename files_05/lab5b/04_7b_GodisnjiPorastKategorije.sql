WITH params AS (SELECT 2013 AS godina),
tekuca AS (
    SELECT dbo.dimproduct.categoryname AS kategorija, SUM(dbo.factsales.salesamount) AS iznos
    FROM dbo.factsales
    JOIN dbo.dimdate ON dbo.dimdate.datekey = dbo.factsales.orderdatekey
    JOIN dbo.dimproduct ON dbo.dimproduct.productkey = dbo.factsales.productkey
    CROSS JOIN params
    WHERE dbo.dimdate.calendaryear = params.godina
    GROUP BY dbo.dimproduct.categoryname
),
prethodna AS (
    SELECT dbo.dimproduct.categoryname AS kategorija, SUM(dbo.factsales.salesamount) AS iznos
    FROM dbo.factsales
    JOIN dbo.dimdate ON dbo.dimdate.datekey = dbo.factsales.orderdatekey
    JOIN dbo.dimproduct ON dbo.dimproduct.productkey = dbo.factsales.productkey
    CROSS JOIN params
    WHERE dbo.dimdate.calendaryear = params.godina - 1
    GROUP BY dbo.dimproduct.categoryname
)
SELECT COALESCE(tekuca.kategorija, prethodna.kategorija) AS kategorija,
       ROUND(COALESCE(tekuca.iznos, 0), 2) AS iznosgodina,
       ROUND(COALESCE(prethodna.iznos, 0), 2) AS iznosprethodna,
       ROUND(COALESCE(tekuca.iznos, 0) - COALESCE(prethodna.iznos, 0), 2) AS razlika,
       CASE WHEN COALESCE(prethodna.iznos, 0) = 0 THEN NULL
            ELSE ROUND(100.0 * (COALESCE(tekuca.iznos, 0) - COALESCE(prethodna.iznos, 0))
                       / prethodna.iznos, 2)
       END AS postotnapromjena
FROM tekuca
FULL OUTER JOIN prethodna ON tekuca.kategorija = prethodna.kategorija
ORDER BY kategorija;
