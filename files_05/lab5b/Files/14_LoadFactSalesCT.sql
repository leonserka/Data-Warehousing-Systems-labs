USE LabDW;
GO
-- Pokrenuti nakon pripreme staginga dimenzija i EXEC etl.usp_LoadDimenzije.
-- CT i pocetnu verziju prethodno pripremaju skripte 10 i 11.
-- Skripta kreira proceduru za cinjenicu i na kraju je odmah poziva.
CREATE OR ALTER PROCEDURE etl.usp_LoadFactSalesCT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ZadnjaVerzija bigint, @NovaVerzija bigint;
    DECLARE @NoveStavke int, @PromijenjeneStavke int, @BrojAgregata int;

    BEGIN TRY
        SET TRANSACTION ISOLATION LEVEL SNAPSHOT;
        BEGIN TRANSACTION;

        SELECT @ZadnjaVerzija=LastChangeTrackingVersion
        FROM etl.LoadState WHERE ProcessName=N'FactSales';
        IF @ZadnjaVerzija IS NULL
            THROW 51820, 'Najprije pripremite pocetno CT stanje skriptom 11.', 1;

        -- CT verzije citamo u izvornoj bazi.
        EXEC AdventureWorks2019.sys.sp_executesql N'
            IF @Verzija<CHANGE_TRACKING_MIN_VALID_VERSION(OBJECT_ID(N''Sales.SalesOrderHeader''))
               OR @Verzija<CHANGE_TRACKING_MIN_VALID_VERSION(OBJECT_ID(N''Sales.SalesOrderDetail''))
               OR @Verzija<CHANGE_TRACKING_MIN_VALID_VERSION(OBJECT_ID(N''Production.Product''))
                THROW 51821, ''CT verzija je zastarjela; ponovite pocetno stanje.'', 1;
            SET @NovaVerzija=CHANGE_TRACKING_CURRENT_VERSION();',
            N'@Verzija bigint, @NovaVerzija bigint OUTPUT',
            @Verzija=@ZadnjaVerzija, @NovaVerzija=@NovaVerzija OUTPUT;

        SELECT @NoveStavke=COUNT(CASE WHEN ct.SYS_CHANGE_OPERATION='I' THEN 1 END),
               @PromijenjeneStavke=COUNT(CASE WHEN ct.SYS_CHANGE_OPERATION='U' THEN 1 END)
        FROM CHANGETABLE(CHANGES AdventureWorks2019.Sales.SalesOrderDetail,@ZadnjaVerzija) AS ct;

        -- 1. Narudzbe koje imaju novo/promijenjeno zaglavlje ili stavku.
        SELECT ct.SalesOrderID INTO #Narudzbe
        FROM CHANGETABLE(CHANGES AdventureWorks2019.Sales.SalesOrderHeader,@ZadnjaVerzija) AS ct
        UNION
        SELECT ct.SalesOrderID
        FROM CHANGETABLE(CHANGES AdventureWorks2019.Sales.SalesOrderDetail,@ZadnjaVerzija) AS ct
        UNION
        -- Vec ucitana buduca prodaja treba novu, prethodno ucitanu SCD2 verziju.
        SELECT s.SalesOrderID
        FROM stg.SalesOrderDetail AS s
        JOIN stg.SalesOrderHeader AS h ON h.SalesOrderID=s.SalesOrderID
        JOIN CHANGETABLE(CHANGES AdventureWorks2019.Production.Product,@ZadnjaVerzija) AS ct
            ON ct.ProductID=s.ProductID
        JOIN dbo.DimProduct AS p ON p.ProductID=s.ProductID AND p.IsCurrent=1
        WHERE h.OrderDate>=p.DatumOd;

        -- 2. Stari i novi datumi trebaju ponovni izracun prodaje.
        SELECT CONVERT(date,h.OrderDate) AS FullDate INTO #Datumi
        FROM stg.SalesOrderHeader AS h JOIN #Narudzbe AS n ON n.SalesOrderID=h.SalesOrderID
        UNION
        SELECT CONVERT(date,h.OrderDate)
        FROM AdventureWorks2019.Sales.SalesOrderHeader AS h
        JOIN #Narudzbe AS n ON n.SalesOrderID=h.SalesOrderID;

        -- 3. Osvjezi samo zahvacene narudzbe u stagingu prodaje.
        DELETE d FROM stg.SalesOrderDetail AS d
        JOIN #Narudzbe AS n ON n.SalesOrderID=d.SalesOrderID;
        DELETE h FROM stg.SalesOrderHeader AS h
        JOIN #Narudzbe AS n ON n.SalesOrderID=h.SalesOrderID;

        INSERT INTO stg.SalesOrderHeader(SalesOrderID,OrderDate,CustomerID,TerritoryID)
        SELECT h.SalesOrderID,h.OrderDate,h.CustomerID,h.TerritoryID
        FROM AdventureWorks2019.Sales.SalesOrderHeader AS h
        JOIN #Narudzbe AS n ON n.SalesOrderID=h.SalesOrderID;

        INSERT INTO stg.SalesOrderDetail(SalesOrderDetailID,SalesOrderID,ProductID,OrderQty,LineTotal)
        SELECT d.SalesOrderDetailID,d.SalesOrderID,d.ProductID,d.OrderQty,d.LineTotal
        FROM AdventureWorks2019.Sales.SalesOrderDetail AS d
        JOIN #Narudzbe AS n ON n.SalesOrderID=d.SalesOrderID
        JOIN stg.SalesOrderHeader AS h ON h.SalesOrderID=d.SalesOrderID;

        -- Dopuni kalendar ako je neki datum nov.
        INSERT INTO dbo.DimDate(FullDate,CalendarYear,CalendarQuarter,MonthNumber,DayOfMonth)
        SELECT x.FullDate,YEAR(x.FullDate),DATEPART(quarter,x.FullDate),MONTH(x.FullDate),DAY(x.FullDate)
        FROM #Datumi AS x
        WHERE NOT EXISTS(SELECT 1 FROM dbo.DimDate AS d WHERE d.FullDate=x.FullDate);

        -- 4. Zamijeni agregate zahvacenih dana iz SVIH staging stavki tih dana.
        -- Time UPDATE stare stavke ne pribrajamo jos jednom starom iznosu.
        DELETE f FROM dbo.FactSales AS f
        JOIN dbo.DimDate AS d ON d.DateKey=f.OrderDateKey
        JOIN #Datumi AS x ON x.FullDate=d.FullDate;

        INSERT INTO dbo.FactSales
            (OrderDateKey,CustomerKey,ProductKey,SalesTerritoryKey,OrderQty,SalesAmount)
        SELECT dd.DateKey,dc.CustomerKey,dp.ProductKey,dt.SalesTerritoryKey,
               SUM(CONVERT(bigint,s.OrderQty)),SUM(s.LineTotal)
        FROM stg.SalesOrderDetail AS s
        JOIN stg.SalesOrderHeader AS h ON h.SalesOrderID=s.SalesOrderID
        JOIN #Datumi AS x ON x.FullDate=CONVERT(date,h.OrderDate)
        JOIN dbo.DimDate AS dd ON dd.FullDate=x.FullDate
        JOIN dbo.DimCustomer AS dc ON dc.CustomerID=h.CustomerID
        JOIN dbo.DimSalesTerritory AS dt ON dt.TerritoryID=COALESCE(h.TerritoryID,0)
        JOIN dbo.DimProduct AS dp ON dp.ProductID=s.ProductID
            AND h.OrderDate>=dp.DatumOd AND h.OrderDate<dp.DatumDo
        GROUP BY dd.DateKey,dc.CustomerKey,dp.ProductKey,dt.SalesTerritoryKey;
        SET @BrojAgregata=@@ROWCOUNT;

        -- 5. Spremi verziju tek kada su cinjenice uspjesno ucitane.
        UPDATE etl.LoadState
        SET LastChangeTrackingVersion=@NovaVerzija,
            LastSalesOrderDetailID=(SELECT COALESCE(MAX(SalesOrderDetailID),0) FROM stg.SalesOrderDetail)
        WHERE ProcessName=N'FactSales';

        COMMIT TRANSACTION;
        SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
        SELECT @NoveStavke AS BrojNovihStavki,
               @PromijenjeneStavke AS BrojPromijenjenihStavki,
               @BrojAgregata AS BrojObnovljenihAgregata;
    END TRY
    BEGIN CATCH
        IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
        SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
        THROW;
    END CATCH;
END;
GO

EXEC etl.usp_LoadFactSalesCT;
GO
