DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM stg.salesorderdetail) THEN
        CALL etl.usp_loadfactsalesfull();
    ELSE
        RAISE NOTICE 'Nema novih stavki. Full load nije potreban.';
    END IF;
END;
$$;
