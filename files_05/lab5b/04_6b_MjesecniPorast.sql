WITH prodaja AS (
    SELECT date_trunc('month', dbo.dimdate.fulldate)::date AS mjesec,
           SUM(dbo.factsales.salesamount) AS iznos
    FROM dbo.factsales
    JOIN dbo.dimdate ON dbo.dimdate.datekey = dbo.factsales.orderdatekey
    GROUP BY date_trunc('month', dbo.dimdate.fulldate)::date
), kalendar AS (
    SELECT generate_series(MIN(mjesec)::timestamp, MAX(mjesec)::timestamp, interval '1 month')::date AS mjesec
    FROM prodaja
), usporedba AS (
    SELECT kalendar.mjesec, COALESCE(prodaja.iznos, 0) AS iznos,
           lag(COALESCE(prodaja.iznos, 0)) OVER (ORDER BY kalendar.mjesec) AS prethodnimjesec
    FROM kalendar LEFT JOIN prodaja ON prodaja.mjesec = kalendar.mjesec
)
SELECT mjesec, iznos, prethodnimjesec, iznos - prethodnimjesec AS razlika,
       round(100 * (iznos - prethodnimjesec) / NULLIF(prethodnimjesec, 0), 2) AS postotnapromjena
FROM usporedba ORDER BY mjesec;
