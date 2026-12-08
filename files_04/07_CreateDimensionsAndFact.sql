-- Zadatak 7. Tri dimenzije i tablica FactSales. Prvo pokreni zadatak 6.
BEGIN;
CREATE TABLE IF NOT EXISTS dbo.dimcustomer (
    customerkey integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customerid integer NOT NULL UNIQUE,
    customername varchar(200) NOT NULL,
    customertype varchar(10) NOT NULL,
    demographics xml
);

CREATE TABLE IF NOT EXISTS dbo.dimsalesterritory (
    salesterritorykey integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    territoryid integer NOT NULL UNIQUE,
    territoryname varchar(50) NOT NULL,
    countryregioncode varchar(3) NOT NULL,
    territorygroup varchar(50) NOT NULL
);

CREATE TABLE IF NOT EXISTS dbo.dimproduct (
    productkey integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    productid integer NOT NULL,
    productnumber varchar(25) NOT NULL,
    productname varchar(50) NOT NULL,
    color varchar(15) NOT NULL,
    subcategoryname varchar(50) NOT NULL,
    categoryname varchar(50) NOT NULL,
    datumod timestamp NOT NULL,
    datumdo timestamp NOT NULL DEFAULT timestamp '9999-12-31',
    iscurrent boolean NOT NULL DEFAULT true,
    UNIQUE (productid, datumod),
    CHECK (datumod < datumdo),
    CHECK (NOT iscurrent OR datumdo = timestamp '9999-12-31')
);
CREATE UNIQUE INDEX IF NOT EXISTS dimproduct_current_productid
    ON dbo.dimproduct (productid) WHERE iscurrent;

CREATE TABLE IF NOT EXISTS dbo.factsales (
    orderdatekey integer NOT NULL REFERENCES dbo.dimdate(datekey),
    customerkey integer NOT NULL REFERENCES dbo.dimcustomer(customerkey),
    productkey integer NOT NULL REFERENCES dbo.dimproduct(productkey),
    salesterritorykey integer NOT NULL REFERENCES dbo.dimsalesterritory(salesterritorykey),
    orderqty bigint NOT NULL,
    salesamount numeric(28,6) NOT NULL,
    PRIMARY KEY (orderdatekey, customerkey, productkey, salesterritorykey)
);
COMMIT;
