/* Pokrenuti jednom nakon 10, prije testnih INSERT/UPDATE naredbi.
   Postojecim procedurama Laba4 uskladjujemo pocetnu snimku i spremamo njezinu
   CT verziju. Nakon toga za daljnje ucitavanje koristimo samo CT proceduru. */
USE AdventureWorks2019;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET TRANSACTION ISOLATION LEVEL SNAPSHOT;

BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @Verzija bigint = CHANGE_TRACKING_CURRENT_VERSION();
    DECLARE @DatumPromjene datetime2(0) = SYSDATETIME();

    EXEC LabDW.etl.usp_LoadStaging;
    EXEC LabDW.etl.usp_LoadDimDate;
    EXEC LabDW.etl.usp_LoadDimCustomer;
    EXEC LabDW.etl.usp_LoadDimSalesTerritory;
    EXEC LabDW.etl.usp_LoadDimProductSCD2 @DatumPromjene = @DatumPromjene;
    EXEC LabDW.etl.usp_LoadFactSalesFull;

    UPDATE LabDW.etl.LoadState
    SET LastChangeTrackingVersion = @Verzija
    WHERE ProcessName = N'FactSales';

    COMMIT TRANSACTION;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    SELECT * FROM LabDW.etl.LoadState WHERE ProcessName = N'FactSales';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    THROW;
END CATCH;
GO
