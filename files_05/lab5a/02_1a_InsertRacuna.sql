DO $$
DECLARE
    v_racun integer;
    v_redak integer;
    v_broj integer;
BEGIN
    PERFORM pg_advisory_xact_lock(505001);
    SELECT count(*) INTO v_broj FROM sales.salesorderheader
    WHERE comment IN ('Lab5a test 1', 'Lab5a test 2', 'Lab5a test 3');
    IF v_broj = 3 THEN
        RAISE NOTICE 'Tri testna računa već postoje. Nisu ponovno dodani.';
        RETURN;
    ELSIF v_broj <> 0 THEN
        RAISE EXCEPTION 'Djelomičan Lab5a test. Prvo provjeri postojeće račune.';
    END IF;
    FOR v_redak IN 1..3 LOOP
        INSERT INTO sales.salesorderheader (orderdate, customerid, territoryid, comment)
        VALUES (CASE WHEN v_redak < 3 THEN timestamp '2026-10-01' ELSE timestamp '2026-10-05' END,
                18759, 6, 'Lab5a test ' || v_redak)
        RETURNING salesorderid INTO v_racun;
        INSERT INTO sales.salesorderdetail
            (salesorderid, productid, orderqty, unitprice, unitpricediscount, linetotal)
        VALUES (v_racun, 878, v_redak + 1, 21.98, 0, 0);
    END LOOP;
END;
$$;
