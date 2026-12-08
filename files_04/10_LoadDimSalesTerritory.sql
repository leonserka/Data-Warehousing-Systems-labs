-- Zadatak 10. Teritoriji, SCD tip 1.
CREATE OR REPLACE PROCEDURE etl.usp_loaddimsalesterritory()
LANGUAGE plpgsql
AS $$
BEGIN
    LOCK TABLE stg.salesterritory IN SHARE MODE;
    LOCK TABLE dbo.dimsalesterritory IN SHARE ROW EXCLUSIVE MODE;

    INSERT INTO dbo.dimsalesterritory
        (territoryid, territoryname, countryregioncode, territorygroup)
    VALUES (0, 'Nije navedeno', 'N/A', 'Nije navedeno')
    ON CONFLICT (territoryid) DO NOTHING;

    INSERT INTO dbo.dimsalesterritory
        (territoryid, territoryname, countryregioncode, territorygroup)
    SELECT territoryid, territoryname, countryregioncode, territorygroup
    FROM stg.salesterritory
    ON CONFLICT (territoryid) DO UPDATE
        SET territoryname = EXCLUDED.territoryname,
            countryregioncode = EXCLUDED.countryregioncode,
            territorygroup = EXCLUDED.territorygroup
        WHERE (dbo.dimsalesterritory.territoryname,
               dbo.dimsalesterritory.countryregioncode,
               dbo.dimsalesterritory.territorygroup)
              IS DISTINCT FROM
              (EXCLUDED.territoryname, EXCLUDED.countryregioncode, EXCLUDED.territorygroup);
END;
$$;

CALL etl.usp_loaddimsalesterritory();
