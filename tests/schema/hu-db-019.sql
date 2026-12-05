\set ON_ERROR_STOP on
BEGIN;
SET LOCAL TIME ZONE 'UTC';
DO $test$
DECLARE
    actor BIGINT;
    store_a BIGINT;
    store_b BIGINT;
    product_fixture BIGINT;
    cash_id SMALLINT;
    transfer_id SMALLINT;
    expected_sale BIGINT;
    cash_net NUMERIC;
    transfer_net NUMERIC;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu019', 'Test', 'Owner', 'hu019@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-019 Store A') RETURNING store_id INTO store_a;
    INSERT INTO stores.stores (name) VALUES ('HU-019 Store B') RETURNING store_id INTO store_b;
    INSERT INTO catalog.products (name) VALUES ('HU-019 Product') RETURNING product_id INTO product_fixture;
    SELECT payment_method_id INTO STRICT cash_id FROM sales.payment_methods WHERE name = 'cash';
    SELECT payment_method_id INTO STRICT transfer_id FROM sales.payment_methods WHERE name = 'transfer';

    INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at)
    VALUES (store_a, actor, cash_id, TIMESTAMPTZ '2026-01-02 05:00:00+00') RETURNING sale_number INTO expected_sale;
    WITH other_sales AS (
        INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at, voided_at, voided_by_user_id, void_reason)
        VALUES (store_a, actor, cash_id, '2026-01-02 04:59:59+00', NULL, NULL, NULL),
               (store_a, actor, cash_id, '2026-01-03 05:00:00+00', NULL, NULL, NULL),
               (store_b, actor, cash_id, '2026-01-02 05:00:00+00', NULL, NULL, NULL),
               (store_a, actor, cash_id, '2026-01-02 12:00:00+00', '2026-01-02 13:00:00+00', actor, 'Fixture void')
        RETURNING sale_number
    )
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    SELECT sale_number, product_fixture, 2, 50, 30, DATE '2026-02-01' FROM other_sales
    UNION ALL SELECT expected_sale, product_fixture, 2, 50, 30, DATE '2026-02-01';

    INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, recorded_by_user_id, recorded_at)
    VALUES (store_a, 'income', 999, cash_id, actor, '2026-01-02 04:59:59+00'),
           (store_a, 'income', 100, cash_id, actor, '2026-01-02 05:00:00+00'),
           (store_a, 'expense', 30, cash_id, actor, '2026-01-03 04:59:59+00'),
           (store_a, 'income', 200, transfer_id, actor, '2026-01-02 10:00:00+00'),
           (store_a, 'income', 999, cash_id, actor, '2026-01-03 05:00:00+00'),
           (store_b, 'income', 500, cash_id, actor, '2026-01-02 05:00:00+00');

    IF (SELECT array_agg(sale_number) FROM sales.daily_sale_details
        WHERE store_id = store_a AND business_date = DATE '2026-01-02') IS DISTINCT FROM ARRAY[expected_sale]
       OR NOT EXISTS (SELECT FROM sales.daily_sale_details WHERE sale_number = expected_sale AND line_total = 100)
    THEN RAISE EXCEPTION 'Unexpected daily sale details.'; END IF;

    SELECT net_amount INTO STRICT cash_net FROM sales.daily_cash_summary
    WHERE store_id = store_a AND business_date = DATE '2026-01-02' AND payment_method = 'cash'
      AND income = 100 AND expense = 30;
    SELECT net_amount INTO STRICT transfer_net FROM sales.daily_cash_summary
    WHERE store_id = store_a AND business_date = DATE '2026-01-02' AND payment_method = 'transfer';
    IF cash_net <> 70 OR transfer_net <> 200
       OR (SELECT count(*) FROM sales.daily_cash_summary WHERE business_date = DATE '2026-01-02') <> 3
       OR EXISTS (SELECT FROM information_schema.columns WHERE table_schema = 'sales' AND table_name = 'daily_sale_details'
                  AND column_name IN ('unit_cost', 'margin', 'average_cost'))
    THEN RAISE EXCEPTION 'Unexpected daily cash or exposed cost.'; END IF;
END;
$test$;
ROLLBACK;
