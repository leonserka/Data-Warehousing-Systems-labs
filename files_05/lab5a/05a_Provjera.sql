WITH prodaja AS (
    SELECT orderdatekey, SUM(orderqty) AS kolicina, SUM(salesamount) AS iznos
    FROM dbo.factsales GROUP BY orderdatekey
)
SELECT dbo.dimdate.fulldate AS datum, prodaja.kolicina, prodaja.iznos
FROM dbo.dimdate
JOIN prodaja ON prodaja.orderdatekey = dbo.dimdate.datekey
WHERE dbo.dimdate.fulldate BETWEEN date '2026-01-01' AND date '2026-12-10'
  AND prodaja.kolicina > 0
ORDER BY dbo.dimdate.fulldate;

SELECT * FROM etl.loadstate WHERE processname = 'FactSales';
