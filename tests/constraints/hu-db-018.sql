\set ON_ERROR_STOP on
-- Run in a disposable database. This test uses independent PostgreSQL sessions.
CREATE EXTENSION IF NOT EXISTS dblink;
CREATE SCHEMA hu018_fixture;

CREATE TABLE hu018_fixture.fixture AS
WITH actor AS (
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu018', 'Test', 'Owner', 'hu018@example.test', 'fixture-only') RETURNING user_id
), local AS (
    INSERT INTO stores.stores (name) VALUES ('HU-018 Store') RETURNING store_id
), other_local AS (
    INSERT INTO stores.stores (name) VALUES ('HU-018 Other Store') RETURNING store_id
), item AS (
    INSERT INTO catalog.products (name, sale_price, warranty_days)
    VALUES ('HU-018 Product', 90, 30) RETURNING product_id
)
SELECT actor.user_id, local.store_id, other_local.store_id AS other_store_id, item.product_id
FROM actor CROSS JOIN local CROSS JOIN other_local CROSS JOIN item;

WITH receipt AS (
    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    SELECT 'initial', store_id, user_id FROM hu018_fixture.fixture RETURNING receipt_id, store_id
), line AS (
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    SELECT receipt_id, product_id, 5, 100 FROM receipt CROSS JOIN hu018_fixture.fixture
    RETURNING receipt_id, product_id
)
INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
SELECT line.product_id, receipt.store_id, 'receipt', 5, line.receipt_id FROM line JOIN receipt USING (receipt_id);

INSERT INTO catalog.product_store_costs (product_id, store_id, average_cost)
SELECT product_id, store_id, 100 FROM hu018_fixture.fixture;

CREATE FUNCTION hu018_fixture.post_sale(units INTEGER, fail_step INTEGER DEFAULT 0) RETURNS BIGINT
LANGUAGE plpgsql AS $function$
DECLARE
    fixture hu018_fixture.fixture%ROWTYPE;
    receipt BIGINT;
    sold_time TIMESTAMPTZ;
    current_cost NUMERIC;
    price NUMERIC;
    warranty INTEGER;
    payment SMALLINT;
BEGIN
    SELECT * INTO STRICT fixture FROM hu018_fixture.fixture;
    -- The existing product/local cost row is the lock shared by posting transactions.
    SELECT average_cost INTO STRICT current_cost FROM catalog.product_store_costs
    WHERE product_id = fixture.product_id AND store_id = fixture.store_id FOR UPDATE;
    IF COALESCE((SELECT quantity_on_hand FROM inventory.stock_balances
                 WHERE product_id = fixture.product_id AND store_id = fixture.store_id), 0) < units THEN
        RAISE EXCEPTION 'Insufficient stock';
    END IF;
    SELECT sale_price, warranty_days INTO STRICT price, warranty FROM catalog.products WHERE product_id = fixture.product_id;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';
    INSERT INTO sales.sales (store_id, user_id, payment_method_id)
    VALUES (fixture.store_id, fixture.user_id, payment) RETURNING sale_number, sold_at INTO receipt, sold_time;
    IF fail_step = 1 THEN RAISE EXCEPTION 'Injected failure 1'; END IF;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (receipt, fixture.product_id, units, price, current_cost, (sold_time AT TIME ZONE 'America/Bogota')::date + warranty);
    IF fail_step = 2 THEN RAISE EXCEPTION 'Injected failure 2'; END IF;
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
    VALUES (fixture.product_id, fixture.store_id, 'sale', -units, receipt);
    IF fail_step = 3 THEN RAISE EXCEPTION 'Injected failure 3'; END IF;
    INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, sale_number, recorded_by_user_id)
    VALUES (fixture.store_id, 'income', units * price, payment, receipt, fixture.user_id);
    IF fail_step = 4 THEN RAISE EXCEPTION 'Injected failure 4'; END IF;
    IF price < current_cost THEN
        WITH alert AS (
            INSERT INTO audit.notifications (notification_type_id, store_id, message)
            SELECT notification_type_id, fixture.store_id, 'Sale below cost'
            FROM audit.notification_types WHERE code = 'sale_below_cost' RETURNING notification_id
        )
        INSERT INTO audit.notification_recipients (notification_id, user_id)
        SELECT notification_id, fixture.user_id FROM alert;
    END IF;
    RETURN receipt;
END;
$function$;

DO $test$
DECLARE
    connection TEXT := format('dbname=%L user=%L', current_database(), current_user);
    fixture hu018_fixture.fixture%ROWTYPE;
    stage INTEGER;
    sale_id BIGINT;
    second_id BIGINT;
    committed_count INTEGER;
BEGIN
    SELECT * INTO STRICT fixture FROM hu018_fixture.fixture;
    PERFORM dblink_connect('hu018_writer', connection);
    FOR stage IN 1..4 LOOP
        PERFORM * FROM dblink('hu018_writer', format('SELECT hu018_fixture.post_sale(2,%s)', stage), FALSE) AS t(id BIGINT);
        IF dblink_error_message('hu018_writer') NOT LIKE '%Injected failure ' || stage || '%' THEN
            RAISE EXCEPTION 'Expected failure at stage %.', stage;
        END IF;
        SELECT n INTO STRICT committed_count FROM dblink(connection,
            'SELECT (SELECT count(*) FROM sales.sales) + (SELECT count(*) FROM sales.sale_lines) +
                    (SELECT count(*) FROM sales.cash_movements) +
                    (SELECT count(*) FROM inventory.stock_movements WHERE sale_number IS NOT NULL) +
                    (SELECT count(*) FROM inventory.stock_balances WHERE quantity_on_hand <> 5)'
        ) AS t(n BIGINT);
        IF committed_count <> 0 THEN RAISE EXCEPTION 'Rollback left partial changes at stage %.', stage; END IF;
    END LOOP;

    BEGIN
        INSERT INTO stores.sellers (name, store_id) VALUES ('HU-018 Foreign Seller', fixture.other_store_id);
        INSERT INTO sales.sales (store_id, user_id, seller_id, payment_method_id)
        SELECT fixture.store_id, fixture.user_id, s.seller_id, p.payment_method_id
        FROM stores.sellers AS s CROSS JOIN sales.payment_methods AS p
        WHERE s.name = 'HU-018 Foreign Seller' AND p.name = 'cash';
        RAISE EXCEPTION 'Expected rejection of a seller from another store.';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;

    SELECT id INTO STRICT sale_id FROM dblink('hu018_writer', 'SELECT hu018_fixture.post_sale(2)') AS t(id BIGINT);
    IF NOT EXISTS (
        SELECT FROM sales.sales AS s JOIN sales.sale_lines AS l USING (sale_number)
        JOIN sales.cash_movements AS c USING (sale_number)
        WHERE s.sale_number = sale_id AND l.unit_price = 90 AND l.unit_cost = 100
          AND l.warranty_expires_on = (s.sold_at AT TIME ZONE 'America/Bogota')::date + 30 AND c.amount = 180
    ) OR NOT EXISTS (SELECT FROM inventory.stock_balances WHERE quantity_on_hand = 3)
      OR NOT EXISTS (SELECT FROM audit.notifications AS n JOIN audit.notification_types AS t USING (notification_type_id)
                     WHERE t.code = 'sale_below_cost' AND n.store_id = fixture.store_id) THEN
        RAISE EXCEPTION 'Expected sale, snapshots, remaining stock, cash and alert.';
    END IF;

    SELECT id INTO STRICT second_id FROM dblink('hu018_writer', 'SELECT hu018_fixture.post_sale(2)') AS t(id BIGINT);
    IF second_id = sale_id THEN RAISE EXCEPTION 'Duplicate receipt.'; END IF;

    PERFORM dblink_connect('hu018_competitor', connection);
    PERFORM dblink_exec('hu018_writer', 'BEGIN');
    PERFORM * FROM dblink('hu018_writer', 'SELECT hu018_fixture.post_sale(1)') AS t(id BIGINT);
    IF dblink_send_query('hu018_competitor', 'SELECT hu018_fixture.post_sale(1)') <> 1 THEN
        RAISE EXCEPTION 'Unable to start the competing request.';
    END IF;
    PERFORM dblink_exec('hu018_writer', 'COMMIT');
    PERFORM * FROM dblink_get_result('hu018_competitor', FALSE) AS t(id BIGINT);
    IF dblink_error_message('hu018_competitor') NOT LIKE '%Insufficient stock%'
       OR (SELECT count(*) FROM sales.sales) <> 3
       OR NOT EXISTS (SELECT FROM inventory.stock_balances WHERE quantity_on_hand = 0) THEN
        RAISE EXCEPTION 'Expected only one successful sale of the last unit.';
    END IF;
    PERFORM dblink_disconnect('hu018_competitor');
    PERFORM dblink_disconnect('hu018_writer');
END;
$test$;
