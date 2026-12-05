\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    actor BIGINT;
    shop BIGINT;
    other_shop BIGINT;
    item BIGINT;
    payment SMALLINT;
    sale_id BIGINT;
    receipt_ids BIGINT[] := ARRAY[]::bigint[];
    exported_ids BIGINT[];
    exported_total NUMERIC;
    report_total NUMERIC;
    event_time TIMESTAMPTZ;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu032', 'Test', 'Owner', 'hu032@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-032 Store') RETURNING store_id INTO shop;
    INSERT INTO stores.stores (name) VALUES ('HU-032 Other Store') RETURNING store_id INTO other_shop;
    INSERT INTO catalog.products (name) VALUES ('HU-032 Product') RETURNING product_id INTO item;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';

    FOREACH event_time IN ARRAY ARRAY[
        TIMESTAMPTZ '2026-01-02 05:00+00', TIMESTAMPTZ '2026-01-02 05:00+00',
        TIMESTAMPTZ '2026-01-03 05:00+00'
    ] LOOP
        INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at)
        VALUES (shop, actor, payment, event_time) RETURNING sale_number INTO sale_id;
        receipt_ids := array_append(receipt_ids, sale_id);
        INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
        VALUES (sale_id, item, 2, 50, 30, DATE '2026-02-01');
    END LOOP;
    INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at)
    VALUES (other_shop, actor, payment, '2026-01-02 05:00+00') RETURNING sale_number INTO sale_id;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (sale_id, item, 1, 900, 30, DATE '2026-02-01');

    SELECT array_agg(sale_number ORDER BY sold_at, sale_number, product_id), SUM(line_total)
    INTO exported_ids, exported_total
    FROM sales.report_sale_lines
    WHERE store_id = shop AND product_id = item
      AND sold_at >= TIMESTAMPTZ '2026-01-02 05:00+00'
      AND sold_at < TIMESTAMPTZ '2026-01-03 05:00+00';

    SELECT SUM(revenue) INTO report_total FROM sales.daily_profit_loss_with_shortages
    WHERE store_id = shop AND product_id = item AND business_date = DATE '2026-01-02';

    IF exported_ids IS DISTINCT FROM receipt_ids[1:2]
       OR exported_total IS DISTINCT FROM 200
       OR exported_total IS DISTINCT FROM report_total
    THEN RAISE EXCEPTION 'Unexpected export rows, deterministic order or total.'; END IF;
END;
$test$;
ROLLBACK;
