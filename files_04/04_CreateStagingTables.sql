-- Zadatak 4. Pet staging tablica u bazi labdw.
BEGIN;
CREATE TABLE IF NOT EXISTS stg.product (
    productid integer PRIMARY KEY,
    productnumber varchar(25) NOT NULL,
    productname varchar(50) NOT NULL,
    color varchar(15) NOT NULL,
    subcategoryname varchar(50) NOT NULL,
    categoryname varchar(50) NOT NULL
);
CREATE TABLE IF NOT EXISTS stg.customer (
    customerid integer PRIMARY KEY,
    customername varchar(200) NOT NULL,
    customertype varchar(10) NOT NULL,
    demographics xml
);
CREATE TABLE IF NOT EXISTS stg.salesterritory (
    territoryid integer PRIMARY KEY,
    territoryname varchar(50) NOT NULL,
    countryregioncode varchar(3) NOT NULL,
    territorygroup varchar(50) NOT NULL
);
CREATE TABLE IF NOT EXISTS stg.salesorderheader (
    salesorderid integer PRIMARY KEY,
    orderdate timestamp(3) NOT NULL,
    customerid integer NOT NULL,
    territoryid integer
);
CREATE TABLE IF NOT EXISTS stg.salesorderdetail (
    salesorderdetailid integer PRIMARY KEY,
    salesorderid integer NOT NULL,
    productid integer NOT NULL,
    orderqty smallint NOT NULL,
    linetotal numeric(28,6) NOT NULL
);
COMMIT;
