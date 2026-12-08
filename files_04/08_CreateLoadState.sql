-- Zadatak 8. Kontrolna tocka zadnje ucitane stavke.
CREATE TABLE IF NOT EXISTS etl.loadstate (
    processname varchar(50) PRIMARY KEY,
    lastsalesorderdetailid integer NOT NULL
);
