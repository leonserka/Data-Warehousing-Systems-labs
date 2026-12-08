DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM etl.loadstate WHERE processname = 'FactSales' AND ctpendingversion IS NOT NULL) THEN
        RAISE EXCEPTION 'CT serija nije završena. Ponovno uključi CT i dovrši ili ponovi početnu snimku.';
    END IF;
    UPDATE etl.loadstate SET lastchangetrackingversion = NULL WHERE processname = 'FactSales';
END;
$$;
SELECT * FROM etl.loadstate WHERE processname = 'FactSales';
