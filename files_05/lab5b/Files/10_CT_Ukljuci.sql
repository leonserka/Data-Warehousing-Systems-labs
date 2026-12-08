USE master;
GO
ALTER DATABASE AdventureWorks2019 SET ALLOW_SNAPSHOT_ISOLATION ON;
ALTER DATABASE LabDW SET ALLOW_SNAPSHOT_ISOLATION ON;

IF NOT EXISTS
    (SELECT 1 FROM sys.change_tracking_databases
     WHERE database_id = DB_ID(N'AdventureWorks2019'))
    ALTER DATABASE AdventureWorks2019 SET CHANGE_TRACKING = ON
        (CHANGE_RETENTION = 7 DAYS, AUTO_CLEANUP = ON);
GO

USE AdventureWorks2019;
GO
IF NOT EXISTS (SELECT 1 FROM sys.change_tracking_tables
               WHERE object_id = OBJECT_ID(N'Sales.SalesOrderHeader'))
    ALTER TABLE Sales.SalesOrderHeader ENABLE CHANGE_TRACKING;
IF NOT EXISTS (SELECT 1 FROM sys.change_tracking_tables
               WHERE object_id = OBJECT_ID(N'Sales.SalesOrderDetail'))
    ALTER TABLE Sales.SalesOrderDetail ENABLE CHANGE_TRACKING;
IF NOT EXISTS (SELECT 1 FROM sys.change_tracking_tables
               WHERE object_id = OBJECT_ID(N'Sales.SalesTerritory'))
    ALTER TABLE Sales.SalesTerritory ENABLE CHANGE_TRACKING;
IF NOT EXISTS (SELECT 1 FROM sys.change_tracking_tables
               WHERE object_id = OBJECT_ID(N'Sales.Customer'))
    ALTER TABLE Sales.Customer ENABLE CHANGE_TRACKING;
IF NOT EXISTS (SELECT 1 FROM sys.change_tracking_tables
               WHERE object_id = OBJECT_ID(N'Person.Person'))
    ALTER TABLE Person.Person ENABLE CHANGE_TRACKING;
IF NOT EXISTS (SELECT 1 FROM sys.change_tracking_tables
               WHERE object_id = OBJECT_ID(N'Production.Product'))
    ALTER TABLE Production.Product ENABLE CHANGE_TRACKING;
GO

USE LabDW;
GO
-- CT verziju pamtimo u vec postojecoj tablici stanja.
IF COL_LENGTH(N'etl.LoadState', N'LastChangeTrackingVersion') IS NULL
    ALTER TABLE etl.LoadState ADD LastChangeTrackingVersion bigint NULL;
GO
