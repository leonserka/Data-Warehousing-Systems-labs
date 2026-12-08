/* Pokrenuti na kraju laba, nakon posljednjeg ucitavanja i kontrola.
   Podaci u izvoru, stagingu i skladistu ostaju sacuvani. */
USE AdventureWorks2019;
GO

-- Najprije iskljucujemo CT na tablicama ovog laba.
IF EXISTS (SELECT 1 FROM sys.change_tracking_tables
           WHERE object_id = OBJECT_ID(N'Sales.SalesOrderHeader'))
    ALTER TABLE Sales.SalesOrderHeader DISABLE CHANGE_TRACKING;
IF EXISTS (SELECT 1 FROM sys.change_tracking_tables
           WHERE object_id = OBJECT_ID(N'Sales.SalesOrderDetail'))
    ALTER TABLE Sales.SalesOrderDetail DISABLE CHANGE_TRACKING;
IF EXISTS (SELECT 1 FROM sys.change_tracking_tables
           WHERE object_id = OBJECT_ID(N'Sales.SalesTerritory'))
    ALTER TABLE Sales.SalesTerritory DISABLE CHANGE_TRACKING;
IF EXISTS (SELECT 1 FROM sys.change_tracking_tables
           WHERE object_id = OBJECT_ID(N'Sales.Customer'))
    ALTER TABLE Sales.Customer DISABLE CHANGE_TRACKING;
IF EXISTS (SELECT 1 FROM sys.change_tracking_tables
           WHERE object_id = OBJECT_ID(N'Person.Person'))
    ALTER TABLE Person.Person DISABLE CHANGE_TRACKING;
IF EXISTS (SELECT 1 FROM sys.change_tracking_tables
           WHERE object_id = OBJECT_ID(N'Production.Product'))
    ALTER TABLE Production.Product DISABLE CHANGE_TRACKING;

-- CT na bazi mozemo iskljuciti kada vise nema pracenih tablica.
IF NOT EXISTS (SELECT 1 FROM sys.change_tracking_tables)
BEGIN
    IF EXISTS (SELECT 1 FROM sys.change_tracking_databases
               WHERE database_id = DB_ID(N'AdventureWorks2019'))
        ALTER DATABASE AdventureWorks2019 SET CHANGE_TRACKING = OFF;
END
ELSE
    PRINT N'CT na tablicama laba je iskljucen. Druge tablice jos koriste CT baze.';
GO

USE LabDW;
GO
-- Stara verzija ne vrijedi nakon ponovnog ukljucivanja CT-a.
IF COL_LENGTH(N'etl.LoadState', N'LastChangeTrackingVersion') IS NOT NULL
    UPDATE etl.LoadState
    SET LastChangeTrackingVersion = NULL
    WHERE ProcessName = N'FactSales';

-- Za novo izvodjenje laba ponovite 10_CT_Ukljuci.sql i 11_CT_PocetnoStanje.sql.
GO
