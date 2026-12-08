-- Zadatak 9. Definiranje procedure i punjenje staginga.
-- Izvorne foreign tablice povezuju labdw s bazom adventureworks2019.
CREATE OR REPLACE PROCEDURE etl.usp_loadstaging()
LANGUAGE plpgsql
AS $$
BEGIN
    TRUNCATE TABLE stg.product, stg.customer, stg.salesterritory,
                   stg.salesorderheader, stg.salesorderdetail;

    INSERT INTO stg.product
        (productid, productnumber, productname, color, subcategoryname, categoryname)
    SELECT source_production.product.productid,
           source_production.product.productnumber,
           source_production.product.name,
           COALESCE(source_production.product.color, 'Nije navedeno'),
           COALESCE(source_production.productsubcategory.name, 'Nije navedeno'),
           COALESCE(source_production.productcategory.name, 'Nije navedeno')
    FROM source_production.product
    LEFT JOIN source_production.productsubcategory
        ON source_production.productsubcategory.productsubcategoryid = source_production.product.productsubcategoryid
    LEFT JOIN source_production.productcategory
        ON source_production.productcategory.productcategoryid = source_production.productsubcategory.productcategoryid;

    INSERT INTO stg.customer (customerid, customername, customertype, demographics)
    SELECT source_sales.customer.customerid,
           concat_ws(' ', source_person.person.firstname, source_person.person.lastname),
           'Individual', source_person.person.demographics
    FROM source_sales.customer
    JOIN source_person.person
        ON source_person.person.businessentityid = source_sales.customer.personid
    WHERE source_sales.customer.personid IS NOT NULL
      AND source_sales.customer.storeid IS NULL;

    INSERT INTO stg.salesterritory
        (territoryid, territoryname, countryregioncode, territorygroup)
    SELECT territoryid, name, countryregioncode, territorygroup
    FROM source_sales.salesterritory;

    INSERT INTO stg.salesorderheader (salesorderid, orderdate, customerid, territoryid)
    SELECT source_sales.salesorderheader.salesorderid,
           source_sales.salesorderheader.orderdate,
           source_sales.salesorderheader.customerid,
           source_sales.salesorderheader.territoryid
    FROM source_sales.salesorderheader
    JOIN stg.customer ON stg.customer.customerid = source_sales.salesorderheader.customerid;

    INSERT INTO stg.salesorderdetail
        (salesorderdetailid, salesorderid, productid, orderqty, linetotal)
    SELECT source_sales.salesorderdetail.salesorderdetailid,
           source_sales.salesorderdetail.salesorderid,
           source_sales.salesorderdetail.productid,
           source_sales.salesorderdetail.orderqty,
           source_sales.salesorderdetail.linetotal
    FROM source_sales.salesorderdetail
    JOIN stg.salesorderheader ON stg.salesorderheader.salesorderid = source_sales.salesorderdetail.salesorderid;
END;
$$;

CALL etl.usp_loadstaging();
