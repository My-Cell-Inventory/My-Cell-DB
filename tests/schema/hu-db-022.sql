\set ON_ERROR_STOP on
BEGIN;
SET LOCAL TIME ZONE 'UTC';
DO $test$
DECLARE
    actor BIGINT;
    store_a BIGINT;
    store_b BIGINT;
    first_product BIGINT;
    second_product BIGINT;
    payment SMALLINT;
    first_sale BIGINT;
    last_sale BIGINT;
    voided_sale BIGINT;
    sale_count BIGINT;
    sale_amount NUMERIC;
    closure_count BIGINT;
    expected_amount_sum NUMERIC;
    counted_amount_sum NUMERIC;
    difference_sum NUMERIC;
    from_date DATE := DATE '2026-01-02';
    through_date DATE := DATE '2026-01-03';
    start_at TIMESTAMPTZ := from_date::timestamp AT TIME ZONE 'America/Bogota';
    end_at TIMESTAMPTZ := (through_date + 1)::timestamp AT TIME ZONE 'America/Bogota';
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu022', 'Test', 'Owner', 'hu022@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-022 Store A') RETURNING store_id INTO store_a;
    INSERT INTO stores.stores (name) VALUES ('HU-022 Store B') RETURNING store_id INTO store_b;
    INSERT INTO catalog.products (name) VALUES ('HU-022 First Product') RETURNING product_id INTO first_product;
    INSERT INTO catalog.products (name) VALUES ('HU-022 Second Product') RETURNING product_id INTO second_product;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';

    INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at)
    VALUES (store_a, actor, payment, start_at) RETURNING sale_number INTO first_sale;
    INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at)
    VALUES (store_a, actor, payment, end_at - INTERVAL '1 microsecond') RETURNING sale_number INTO last_sale;
    INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at, voided_at, voided_by_user_id, void_reason)
    VALUES (store_a, actor, payment, start_at, start_at, actor, 'Fixture void') RETURNING sale_number INTO voided_sale;

    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (first_sale, first_product, 2, 25, 10, through_date),
           (first_sale, second_product, 1, 40, 10, through_date),
           (last_sale, first_product, 1, 60, 10, through_date),
           (voided_sale, first_product, 1, 75, 10, through_date);
    WITH other_sales AS (
        INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at, deleted_at)
        VALUES (store_b, actor, payment, start_at, NULL),
               (store_a, actor, payment, start_at - INTERVAL '1 second', NULL),
               (store_a, actor, payment, end_at, NULL),
               (store_a, actor, payment, start_at, end_at)
        RETURNING sale_number
    )
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    SELECT sale_number, first_product, 1, 500, 10, through_date FROM other_sales;

    INSERT INTO sales.cash_closures (store_id, closure_date, expected_amount, counted_amount, closed_by_user_id, deleted_at)
    VALUES (store_a, from_date, 90, 80, actor, NULL),
           (store_a, through_date, 60, 65, actor, NULL),
           (store_b, from_date, 500, 500, actor, NULL),
           (store_a, from_date - 1, 500, 500, actor, NULL),
           (store_a, through_date + 1, 500, 500, actor, NULL),
           (store_b, through_date, 100, 90, actor, end_at);

    SELECT count(*), SUM(sale_total) INTO sale_count, sale_amount
    FROM sales.sale_history
    WHERE store_id = store_a AND sold_at >= start_at AND sold_at < end_at AND status = 'active';
    IF sale_count <> 2 OR sale_amount IS DISTINCT FROM 150
       OR NOT EXISTS (SELECT FROM sales.sale_history WHERE sale_number = first_sale AND sale_total = 90 AND business_date = from_date)
       OR NOT EXISTS (SELECT FROM sales.sale_history WHERE sale_number = last_sale AND business_date = through_date)
       OR NOT EXISTS (SELECT FROM sales.sale_history WHERE sale_number = voided_sale AND status = 'voided' AND sale_total = 75)
       OR (SELECT count(*) FROM sales.sale_history WHERE store_id = store_b AND sold_at >= start_at AND sold_at < end_at) <> 1
    THEN RAISE EXCEPTION 'Unexpected sale history or amount.'; END IF;

    SELECT count(*), SUM(expected_amount), SUM(counted_amount), SUM(difference)
    INTO closure_count, expected_amount_sum, counted_amount_sum, difference_sum
    FROM sales.cash_closure_history
    WHERE store_id = store_a AND closure_date BETWEEN from_date AND through_date;
    IF closure_count <> 2 OR expected_amount_sum IS DISTINCT FROM 150
       OR counted_amount_sum IS DISTINCT FROM 145 OR difference_sum IS DISTINCT FROM -5
       OR (SELECT count(*) FROM sales.cash_closure_history WHERE store_id = store_b AND closure_date BETWEEN from_date AND through_date) <> 1
    THEN RAISE EXCEPTION 'Unexpected cash closure history or difference.'; END IF;
END;
$test$;
ROLLBACK;
