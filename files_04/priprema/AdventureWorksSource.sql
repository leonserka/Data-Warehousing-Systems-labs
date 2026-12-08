-- Samo tablice i stupci izvora potrebni za Lab 4. Baza adventureworks2019.
BEGIN;
CREATE SCHEMA IF NOT EXISTS production;
CREATE SCHEMA IF NOT EXISTS person;
CREATE SCHEMA IF NOT EXISTS sales;

CREATE TABLE IF NOT EXISTS production.productcategory (
    productcategoryid integer PRIMARY KEY, name varchar(50) NOT NULL
);
CREATE TABLE IF NOT EXISTS production.productsubcategory (
    productsubcategoryid integer PRIMARY KEY,
    productcategoryid integer NOT NULL REFERENCES production.productcategory(productcategoryid),
    name varchar(50) NOT NULL
);
CREATE TABLE IF NOT EXISTS production.product (
    productid integer PRIMARY KEY, name varchar(50) NOT NULL,
    productnumber varchar(25) NOT NULL, color varchar(15),
    productsubcategoryid integer REFERENCES production.productsubcategory(productsubcategoryid)
);
CREATE TABLE IF NOT EXISTS person.person (
    businessentityid integer PRIMARY KEY,
    firstname varchar(50) NOT NULL, lastname varchar(50) NOT NULL, demographics xml
);
CREATE TABLE IF NOT EXISTS sales.customer (
    customerid integer PRIMARY KEY, personid integer REFERENCES person.person(businessentityid),
    storeid integer
);
CREATE TABLE IF NOT EXISTS sales.salesterritory (
    territoryid integer PRIMARY KEY, name varchar(50) NOT NULL,
    countryregioncode varchar(3) NOT NULL, territorygroup varchar(50) NOT NULL
);
CREATE TABLE IF NOT EXISTS sales.salesorderheader (
    salesorderid integer PRIMARY KEY, orderdate timestamp NOT NULL,
    customerid integer NOT NULL REFERENCES sales.customer(customerid),
    territoryid integer REFERENCES sales.salesterritory(territoryid)
);
CREATE TABLE IF NOT EXISTS sales.salesorderdetail (
    salesorderdetailid integer PRIMARY KEY,
    salesorderid integer NOT NULL REFERENCES sales.salesorderheader(salesorderid),
    productid integer NOT NULL REFERENCES production.product(productid),
    orderqty smallint NOT NULL, linetotal numeric(28,6) NOT NULL
);
COMMIT;
