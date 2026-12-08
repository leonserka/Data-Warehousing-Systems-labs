CREATE OR REPLACE VIEW etl.v_lab5_ctpromjene AS
    SELECT source_ct.changes.*,
           CASE WHEN operation = 'D' THEN 'D'
                WHEN insertversion > etl.loadstate.lastchangetrackingversion THEN 'I'
                ELSE 'U' END AS sys_change_operation
    FROM source_ct.changes
    CROSS JOIN etl.loadstate
    WHERE etl.loadstate.processname = 'FactSales'
      AND changeversion > etl.loadstate.lastchangetrackingversion;

SELECT etl.v_lab5_ctpromjene.parentid AS salesorderid, etl.v_lab5_ctpromjene.rowid AS salesorderdetailid,
       etl.v_lab5_ctpromjene.sys_change_operation,
       source_sales.salesorderdetail.orderqty, source_sales.salesorderdetail.linetotal
FROM etl.v_lab5_ctpromjene
LEFT JOIN source_sales.salesorderdetail
    ON source_sales.salesorderdetail.salesorderdetailid = etl.v_lab5_ctpromjene.rowid
   AND source_sales.salesorderdetail.salesorderid = etl.v_lab5_ctpromjene.parentid
WHERE etl.v_lab5_ctpromjene.sourcetable = 'sales.salesorderdetail'
ORDER BY etl.v_lab5_ctpromjene.changeversion;

SELECT etl.v_lab5_ctpromjene.rowid AS salesorderid, etl.v_lab5_ctpromjene.sys_change_operation,
       source_sales.salesorderheader.orderdate
FROM etl.v_lab5_ctpromjene
LEFT JOIN source_sales.salesorderheader ON source_sales.salesorderheader.salesorderid = etl.v_lab5_ctpromjene.rowid
WHERE etl.v_lab5_ctpromjene.sourcetable = 'sales.salesorderheader'
ORDER BY etl.v_lab5_ctpromjene.changeversion;

SELECT etl.v_lab5_ctpromjene.rowid AS territoryid, etl.v_lab5_ctpromjene.sys_change_operation,
       source_sales.salesterritory.name, source_sales.salesterritory.territorygroup
FROM etl.v_lab5_ctpromjene
LEFT JOIN source_sales.salesterritory ON source_sales.salesterritory.territoryid = etl.v_lab5_ctpromjene.rowid
WHERE etl.v_lab5_ctpromjene.sourcetable = 'sales.salesterritory'
ORDER BY etl.v_lab5_ctpromjene.changeversion;

SELECT etl.v_lab5_ctpromjene.rowid AS customerid, etl.v_lab5_ctpromjene.sys_change_operation,
       source_sales.customer.personid
FROM etl.v_lab5_ctpromjene
LEFT JOIN source_sales.customer ON source_sales.customer.customerid = etl.v_lab5_ctpromjene.rowid
WHERE etl.v_lab5_ctpromjene.sourcetable = 'sales.customer'
ORDER BY etl.v_lab5_ctpromjene.changeversion;

SELECT etl.v_lab5_ctpromjene.rowid AS businessentityid, etl.v_lab5_ctpromjene.sys_change_operation,
       source_person.person.firstname, source_person.person.lastname
FROM etl.v_lab5_ctpromjene
LEFT JOIN source_person.person ON source_person.person.businessentityid = etl.v_lab5_ctpromjene.rowid
WHERE etl.v_lab5_ctpromjene.sourcetable = 'person.person'
ORDER BY etl.v_lab5_ctpromjene.changeversion;

SELECT etl.v_lab5_ctpromjene.rowid AS productid, etl.v_lab5_ctpromjene.sys_change_operation,
       source_production.product.name, source_production.product.color
FROM etl.v_lab5_ctpromjene
LEFT JOIN source_production.product ON source_production.product.productid = etl.v_lab5_ctpromjene.rowid
WHERE etl.v_lab5_ctpromjene.sourcetable = 'production.product'
ORDER BY etl.v_lab5_ctpromjene.changeversion;
