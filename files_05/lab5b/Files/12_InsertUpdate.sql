USE AdventureWorks2019;
GO
-- Jedan testni pokus: novi kupac i teritorij, tri nova racuna te UPDATE-i.
-- Ovu skriptu pokrenuti nakon pocetnog stanja 11.
DECLARE @Teritorij int, @Osoba int, @Kupac int, @Racun int, @Proizvod int;
-- Novi SCD2 proizvod vrijedi od CT ucitavanja. Prodaju stavimo nakon tog trenutka.
DECLARE @Datum datetime = DATEADD(day, 1, CONVERT(date, SYSDATETIME()));

INSERT INTO Sales.SalesTerritory (Name, CountryRegionCode, [Group])
SELECT N'Lab5b podrucje', CountryRegionCode, N'Lab5b Europe'
FROM Sales.SalesTerritory WHERE TerritoryID = 6;
SET @Teritorij = CONVERT(int, SCOPE_IDENTITY());

INSERT INTO Person.BusinessEntity DEFAULT VALUES;
SET @Osoba = CONVERT(int, SCOPE_IDENTITY());

-- Kopiramo valjani XML postojece osobe zbog ugradjenih AW triggera.
INSERT INTO Person.Person
    (BusinessEntityID, PersonType, NameStyle, FirstName, LastName,
     EmailPromotion, Demographics)
SELECT @Osoba, N'IN', 0, N'Lab5b', N'Kupac', 0, p.Demographics
FROM Person.Person AS p
JOIN Sales.Customer AS c ON c.PersonID = p.BusinessEntityID
WHERE c.CustomerID = 18759;

INSERT INTO Sales.Customer (PersonID, StoreID, TerritoryID)
VALUES (@Osoba, NULL, @Teritorij);
SET @Kupac = CONVERT(int, SCOPE_IDENTITY());

-- Novi proizvod koristi postojece osobine/FK predloska, ali novu sifru i naziv.
INSERT INTO Production.Product
    (Name, ProductNumber, MakeFlag, FinishedGoodsFlag, Color,
     SafetyStockLevel, ReorderPoint, StandardCost, ListPrice,
     DaysToManufacture, ProductSubcategoryID, ProductModelID, SellStartDate)
SELECT N'Lab5b proizvod', N'LAB5B-001', MakeFlag, FinishedGoodsFlag, Color,
       SafetyStockLevel, ReorderPoint, StandardCost, ListPrice,
       DaysToManufacture, ProductSubcategoryID, ProductModelID, @Datum
FROM Production.Product WHERE ProductID = 878;
SET @Proizvod = CONVERT(int, SCOPE_IDENTITY());
INSERT INTO Sales.SpecialOfferProduct (SpecialOfferID, ProductID)
VALUES (1, @Proizvod);

-- Promijenjena boja postojeceg proizvoda -> nova SCD2 verzija.
UPDATE Production.Product SET Color = N'Lab5b' WHERE ProductID = 878;

INSERT INTO Sales.SalesOrderHeader
    (OrderDate, DueDate, Status, OnlineOrderFlag, CustomerID, TerritoryID,
     BillToAddressID, ShipToAddressID, ShipMethodID,
     SubTotal, TaxAmt, Freight, Comment)
VALUES (@Datum, DATEADD(day, 7, @Datum), 1, 1, 18759, 6,
        14024, 14024, 1, 0, 0, 0, N'Lab5b test 1');
SET @Racun = CONVERT(int, SCOPE_IDENTITY());
INSERT INTO Sales.SalesOrderDetail
    (SalesOrderID, OrderQty, ProductID, SpecialOfferID, UnitPrice, UnitPriceDiscount)
VALUES (@Racun, 2, 878, 1, 21.98, 0.00);

INSERT INTO Sales.SalesOrderHeader
    (OrderDate, DueDate, Status, OnlineOrderFlag, CustomerID, TerritoryID,
     BillToAddressID, ShipToAddressID, ShipMethodID,
     SubTotal, TaxAmt, Freight, Comment)
VALUES (DATEADD(day, 1, @Datum), DATEADD(day, 8, @Datum), 1, 1, 18759, 6,
        14024, 14024, 1, 0, 0, 0, N'Lab5b test 2');
SET @Racun = CONVERT(int, SCOPE_IDENTITY());
INSERT INTO Sales.SalesOrderDetail
    (SalesOrderID, OrderQty, ProductID, SpecialOfferID, UnitPrice, UnitPriceDiscount)
VALUES (@Racun, 3, 878, 1, 21.98, 0.00);

-- Treci racun koristi upravo dodanog kupca i novo prodajno podrucje.
INSERT INTO Sales.SalesOrderHeader
    (OrderDate, DueDate, Status, OnlineOrderFlag, CustomerID, TerritoryID,
     BillToAddressID, ShipToAddressID, ShipMethodID,
     SubTotal, TaxAmt, Freight, Comment)
VALUES (DATEADD(day, 2, @Datum), DATEADD(day, 9, @Datum), 1, 1, @Kupac, @Teritorij,
        14024, 14024, 1, 0, 0, 0, N'Lab5b test 3');
SET @Racun = CONVERT(int, SCOPE_IDENTITY());
INSERT INTO Sales.SalesOrderDetail
    (SalesOrderID, OrderQty, ProductID, SpecialOfferID, UnitPrice, UnitPriceDiscount)
VALUES (@Racun, 4, @Proizvod, 1, 21.98, 0.00);

-- Jedna vec ucitana A-stavka dobiva vecu kolicinu, uz isti ID.
UPDATE Sales.SalesOrderDetail SET OrderQty = OrderQty + 1
WHERE SalesOrderDetailID =
    (SELECT MAX(d.SalesOrderDetailID)
     FROM Sales.SalesOrderDetail AS d
     JOIN Sales.SalesOrderHeader AS h ON h.SalesOrderID = d.SalesOrderID
     WHERE h.Comment = N'Lab5a test 1' AND h.CustomerID = 18759);

-- Promjena zaglavlja: isti racun i stavke sada pripadaju drugom datumu.
UPDATE Sales.SalesOrderHeader
SET OrderDate = '20261006', DueDate = '20261010'
WHERE SalesOrderID =
    (SELECT MAX(SalesOrderID) FROM Sales.SalesOrderHeader
     WHERE Comment = N'Lab5a test 3' AND CustomerID = 18759);

UPDATE Person.Person SET FirstName = N'Lab5b'
WHERE BusinessEntityID =
    (SELECT PersonID FROM Sales.Customer WHERE CustomerID = 18759);
UPDATE Sales.SalesTerritory SET [Group] = N'Lab5b Europe'
WHERE TerritoryID = 6;

SELECT @Kupac AS NoviCustomerID, @Teritorij AS NoviTerritoryID,
       @Proizvod AS NoviProductID, @Datum AS DatumPrvogNovogRacuna;
GO
