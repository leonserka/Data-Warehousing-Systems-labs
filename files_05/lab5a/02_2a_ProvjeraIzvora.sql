SELECT count(*) AS brojunesenihstavki,
       SUM(source_sales.salesorderdetail.orderqty) AS sumkolicina,
       SUM(source_sales.salesorderdetail.linetotal) AS sumiznos
FROM source_sales.salesorderdetail
JOIN source_sales.salesorderheader
    ON source_sales.salesorderheader.salesorderid = source_sales.salesorderdetail.salesorderid
WHERE source_sales.salesorderheader.orderdate >= date '2026-10-01';
