DO $$
BEGIN
    IF NOT (SELECT prodajaspremljena FROM etl.lab5a_pocetnostanje WHERE id = 1 FOR UPDATE) THEN
        INSERT INTO etl.lab5a_prodajaprije (datum, kolicina, iznos)
        SELECT dbo.dimdate.fulldate, SUM(dbo.factsales.orderqty), SUM(dbo.factsales.salesamount)
        FROM dbo.factsales
        JOIN dbo.dimdate ON dbo.dimdate.datekey = dbo.factsales.orderdatekey
        WHERE dbo.dimdate.fulldate BETWEEN date '2026-01-01' AND date '2026-12-10'
        GROUP BY dbo.dimdate.fulldate;
        UPDATE etl.lab5a_pocetnostanje SET prodajaspremljena = true WHERE id = 1;
    END IF;
END;
$$;

WITH prodaja AS (
    SELECT orderdatekey, SUM(orderqty) AS kolicina, SUM(salesamount) AS iznos
    FROM dbo.factsales
    GROUP BY orderdatekey
)
SELECT dbo.dimdate.fulldate AS datum,
       COALESCE(prodaja.kolicina, 0) AS kolicina,
       COALESCE(prodaja.iznos, 0) AS iznos
FROM dbo.dimdate
LEFT JOIN prodaja ON prodaja.orderdatekey = dbo.dimdate.datekey
WHERE dbo.dimdate.fulldate BETWEEN date '2026-01-01' AND date '2026-12-10'
  AND COALESCE(prodaja.kolicina, 0) > 0
ORDER BY dbo.dimdate.fulldate;
