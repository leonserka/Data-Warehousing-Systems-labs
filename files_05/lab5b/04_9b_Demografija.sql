WITH kupci AS (
    SELECT customerkey,
           COALESCE(NULLIF((xpath('//*[local-name()="Education"]/text()', demographics))[1]::text, ''),
                    'Nije navedeno') AS obrazovanje
    FROM dbo.dimcustomer
)
SELECT dbo.dimdate.calendaryear AS godina, kupci.obrazovanje,
       SUM(dbo.factsales.salesamount) AS prodaja,
       count(DISTINCT dbo.factsales.customerkey) AS aktivnikupci
FROM dbo.factsales
JOIN dbo.dimdate ON dbo.dimdate.datekey = dbo.factsales.orderdatekey
JOIN kupci ON kupci.customerkey = dbo.factsales.customerkey
GROUP BY dbo.dimdate.calendaryear, kupci.obrazovanje
ORDER BY dbo.dimdate.calendaryear, kupci.obrazovanje;
