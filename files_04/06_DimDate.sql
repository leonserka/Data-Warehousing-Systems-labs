-- Zadatak 6. Kreiranje i punjenje dimenzije datuma.
-- PostgreSQL, baza labdw. DateKey je tehnički ključ, FullDate je poslovni ključ.
CREATE TABLE IF NOT EXISTS dbo.dimdate (
    datekey integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fulldate date NOT NULL UNIQUE,
    calendaryear smallint NOT NULL,
    calendarquarter smallint NOT NULL,
    monthnumber smallint NOT NULL,
    dayofmonth smallint NOT NULL
);

CREATE OR REPLACE PROCEDURE etl.usp_loaddimdate()
LANGUAGE sql
AS $$
    INSERT INTO dbo.dimdate
        (fulldate, calendaryear, calendarquarter, monthnumber, dayofmonth)
    SELECT datum::date,
           extract(year FROM datum)::smallint,
           extract(quarter FROM datum)::smallint,
           extract(month FROM datum)::smallint,
           extract(day FROM datum)::smallint
    FROM generate_series(timestamp '2010-01-01', timestamp '2030-12-31', interval '1 day') AS datumi(datum)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.dimdate WHERE dbo.dimdate.fulldate = datum::date)
    ORDER BY datum
    ON CONFLICT (fulldate) DO NOTHING;
$$;

CALL etl.usp_loaddimdate();
