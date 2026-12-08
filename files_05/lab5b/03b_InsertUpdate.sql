DO $$
DECLARE
    v_teritorij integer;
    v_osoba integer;
    v_kupac integer;
    v_proizvod integer;
    v_racun integer;
    v_redak integer;
    v_broj integer;
    v_datum date := current_date + 1;
BEGIN
    PERFORM pg_advisory_xact_lock(505002);
    IF NOT (SELECT enabled FROM ct.control WHERE id = 1) THEN
        RAISE EXCEPTION 'CT mora biti uključen prije testnih promjena.';
    END IF;
    SELECT count(*) INTO v_broj FROM sales.salesorderheader
    WHERE comment IN ('Lab5b test 1', 'Lab5b test 2', 'Lab5b test 3');
    IF v_broj = 3 THEN
        RAISE NOTICE 'Lab5b test je već upisan. INSERT/UPDATE nisu ponovljeni.';
        RETURN;
    ELSIF v_broj <> 0 OR EXISTS (SELECT 1 FROM production.product WHERE productnumber = 'LAB5B-001') THEN
        RAISE EXCEPTION 'Djelomičan Lab5b test. Pregledaj izvor prije ponavljanja.';
    END IF;
    IF (SELECT count(*) FROM sales.salesorderheader WHERE comment LIKE 'Lab5a test %') <> 3 THEN
        RAISE EXCEPTION 'Najprije izvrši Lab5a testne račune.';
    END IF;

    INSERT INTO sales.salesterritory (name, countryregioncode, territorygroup)
    SELECT 'Lab5b podrucje', countryregioncode, 'Lab5b Europe' FROM sales.salesterritory WHERE territoryid = 6
    RETURNING territoryid INTO STRICT v_teritorij;

    INSERT INTO person.person (firstname, lastname, demographics)
    SELECT 'Lab5b', 'Kupac', person.person.demographics
    FROM person.person JOIN sales.customer ON sales.customer.personid = person.person.businessentityid
    WHERE sales.customer.customerid = 18759
    RETURNING businessentityid INTO STRICT v_osoba;

    INSERT INTO sales.customer (personid, storeid, territoryid)
    VALUES (v_osoba, NULL, v_teritorij) RETURNING customerid INTO v_kupac;

    INSERT INTO production.product (name, productnumber, color, productsubcategoryid)
    SELECT 'Lab5b proizvod', 'LAB5B-001', color, productsubcategoryid
    FROM production.product WHERE productid = 878
    RETURNING productid INTO STRICT v_proizvod;
    UPDATE production.product SET color = 'Lab5b' WHERE productid = 878;

    FOR v_redak IN 1..3 LOOP
        INSERT INTO sales.salesorderheader (orderdate, customerid, territoryid, comment)
        VALUES (v_datum + v_redak - 1,
                CASE WHEN v_redak = 3 THEN v_kupac ELSE 18759 END,
                CASE WHEN v_redak = 3 THEN v_teritorij ELSE 6 END,
                'Lab5b test ' || v_redak)
        RETURNING salesorderid INTO v_racun;
        INSERT INTO sales.salesorderdetail
            (salesorderid, productid, orderqty, unitprice, unitpricediscount, linetotal)
        VALUES (v_racun, CASE WHEN v_redak = 3 THEN v_proizvod ELSE 878 END,
                v_redak + 1, 21.98, 0, 0);
    END LOOP;

    UPDATE sales.salesorderdetail SET orderqty = orderqty + 1
    WHERE salesorderdetailid = (
        SELECT MAX(sales.salesorderdetail.salesorderdetailid)
        FROM sales.salesorderdetail
        JOIN sales.salesorderheader ON sales.salesorderheader.salesorderid = sales.salesorderdetail.salesorderid
        WHERE sales.salesorderheader.comment = 'Lab5a test 1' AND sales.salesorderheader.customerid = 18759
    );
    UPDATE sales.salesorderheader SET orderdate = date '2026-10-06'
    WHERE salesorderid = (SELECT MAX(salesorderid) FROM sales.salesorderheader WHERE comment = 'Lab5a test 3');
    UPDATE person.person SET firstname = 'Lab5b'
    WHERE businessentityid = (SELECT personid FROM sales.customer WHERE customerid = 18759);
    UPDATE sales.salesterritory SET territorygroup = 'Lab5b Europe' WHERE territoryid = 6;
    RAISE NOTICE 'Novi kupac %, teritorij %, proizvod %, prvi datum %', v_kupac, v_teritorij, v_proizvod, v_datum;
END;
$$;
