USE AdventureWorks2019;
GO

-- Insert tri nova racuna, svaki s jednom stavkom.
DECLARE @SalesOrderID int;

INSERT INTO Sales.SalesOrderHeader
    (OrderDate, DueDate, Status, OnlineOrderFlag, CustomerID, TerritoryID,
     BillToAddressID, ShipToAddressID, ShipMethodID,
     SubTotal, TaxAmt, Freight, Comment)
VALUES
    ('20261001', '20261005', 1, 1, 18759, 6,
     14024, 14024, 1, 0, 0, 0, N'Lab5a test 1');

SET @SalesOrderID = CONVERT(int, SCOPE_IDENTITY());

INSERT INTO Sales.SalesOrderDetail
    (SalesOrderID, OrderQty, ProductID, SpecialOfferID, UnitPrice, UnitPriceDiscount)
VALUES (@SalesOrderID, 2, 878, 1, 21.98, 0.00);


INSERT INTO Sales.SalesOrderHeader
    (OrderDate, DueDate, Status, OnlineOrderFlag, CustomerID, TerritoryID,
     BillToAddressID, ShipToAddressID, ShipMethodID,
     SubTotal, TaxAmt, Freight, Comment)
VALUES
    ('20261001', '20261005', 1, 1, 18759, 6,
     14024, 14024, 1, 0, 0, 0, N'Lab5a test 2');

SET @SalesOrderID = CONVERT(int, SCOPE_IDENTITY());

INSERT INTO Sales.SalesOrderDetail
    (SalesOrderID, OrderQty, ProductID, SpecialOfferID, UnitPrice, UnitPriceDiscount)
VALUES (@SalesOrderID, 3, 878, 1, 21.98, 0.00);


INSERT INTO Sales.SalesOrderHeader
    (OrderDate, DueDate, Status, OnlineOrderFlag, CustomerID, TerritoryID,
     BillToAddressID, ShipToAddressID, ShipMethodID,
     SubTotal, TaxAmt, Freight, Comment)
VALUES
    ('20261005', '20261007', 1, 1, 18759, 6,
     14024, 14024, 1, 0, 0, 0, N'Lab5a test 3');

SET @SalesOrderID = CONVERT(int, SCOPE_IDENTITY());

INSERT INTO Sales.SalesOrderDetail
    (SalesOrderID, OrderQty, ProductID, SpecialOfferID, UnitPrice, UnitPriceDiscount)
VALUES (@SalesOrderID, 4, 878, 1, 21.98, 0.00);

