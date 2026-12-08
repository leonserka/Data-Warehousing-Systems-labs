INSERT INTO etl.lab5a_pocetnostanje (id, lastsalesorderdetailid)
SELECT 1, lastsalesorderdetailid FROM etl.loadstate WHERE processname = 'FactSales'
ON CONFLICT (id) DO NOTHING;

SELECT lastsalesorderdetailid
FROM etl.loadstate WHERE processname = 'FactSales';

SELECT * FROM etl.lab5a_pocetnostanje;
