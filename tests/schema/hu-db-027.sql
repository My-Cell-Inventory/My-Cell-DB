\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    actor BIGINT;
    owner_id BIGINT;
    shop BIGINT;
    original BIGINT;
    replacement BIGINT;
    payment SMALLINT;
    receipt BIGINT;
    target_sale BIGINT;
    other_shop BIGINT;
    other_sale BIGINT;



BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu027-m', 'Test', 'Manager', 'hu027-m@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu027-o', 'Test', 'Owner', 'hu027-o@example.test', 'fixture-only') RETURNING user_id INTO owner_id;
    INSERT INTO stores.stores (name) VALUES ('HU-027 Store') RETURNING store_id INTO shop;
    INSERT INTO catalog.products (name) VALUES ('HU-027 Original') RETURNING product_id INTO original;
    INSERT INTO catalog.products (name) VALUES ('HU-027 Replacement') RETURNING product_id INTO replacement;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';

    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', shop, actor) RETURNING receipt_id INTO receipt;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (receipt, replacement, 2, 30), (receipt, original, 5, 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (replacement, shop, 'receipt', 2, receipt), (original, shop, 'receipt', 5, receipt);
    INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at)
    VALUES (shop, actor, payment, '2026-01-02 05:00:00+00') RETURNING sale_number INTO target_sale;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (target_sale, original, 2, 50, 30, CURRENT_DATE + 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
    VALUES (original, shop, 'sale', -2, target_sale);

    INSERT INTO stores.stores (name) VALUES ('HU-027 Other Store') RETURNING store_id INTO other_shop;
    INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at)
    VALUES (other_shop, actor, payment, '2026-01-02 05:00:00+00') RETURNING sale_number INTO other_sale;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (other_sale, original, 1, 50, 30, DATE '2026-02-01'),
           (target_sale, replacement, 1, 50, 30, DATE '2026-02-01');
    INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at)
    VALUES (shop, actor, payment, '2026-01-03 05:00:00+00') RETURNING sale_number INTO other_sale;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (other_sale, original, 1, 50, 30, DATE '2026-02-01');

    IF (SELECT array_agg(sale_number) FROM sales.report_sale_lines
        WHERE store_id = shop AND product_id = original
          AND sold_at >= TIMESTAMPTZ '2026-01-02 05:00:00+00'
          AND sold_at < TIMESTAMPTZ '2026-01-03 05:00:00+00') IS DISTINCT FROM ARRAY[target_sale]
    THEN RAISE EXCEPTION 'Unexpected filtered sale lines.'; END IF;

    UPDATE catalog.products SET minimum_stock = 5 WHERE product_id = original;
    UPDATE catalog.products SET minimum_stock = 2 WHERE product_id = replacement;
    INSERT INTO catalog.product_store_costs (product_id, store_id, average_cost)
    VALUES (original, shop, 100);
    IF NOT EXISTS (SELECT FROM inventory.stock_valuation_report WHERE store_id = shop AND product_id = original
                   AND quantity_on_hand = 3 AND inventory_value = 300 AND is_low_stock)
       OR NOT EXISTS (SELECT FROM inventory.stock_valuation_report WHERE store_id = shop AND product_id = replacement
                      AND quantity_on_hand = minimum_stock AND NOT is_low_stock AND inventory_value IS NULL)
    THEN RAISE EXCEPTION 'Unexpected valuation or stock threshold.'; END IF;

    -- Simulate the persistence of alerts selected by the application.
    WITH alerts AS (
        INSERT INTO audit.notifications (notification_type_id, store_id, message)
        SELECT t.notification_type_id, i.store_id, 'Low stock for product ' || i.product_id
        FROM inventory.stock_valuation_report AS i
        CROSS JOIN audit.notification_types AS t
        WHERE i.store_id = shop AND i.is_low_stock AND t.code = 'low_stock'
        RETURNING notification_id
    )
    INSERT INTO audit.notification_recipients (notification_id, user_id)
    SELECT notification_id, owner_id FROM alerts;

    IF (SELECT count(*) FROM audit.notifications AS n
        JOIN audit.notification_recipients AS r USING (notification_id)
        WHERE n.store_id = shop AND r.user_id = owner_id
          AND n.message = 'Low stock for product ' || original) <> 1
       OR (SELECT count(*) FROM audit.notifications WHERE store_id = shop) <> 1
    THEN RAISE EXCEPTION 'Expected one low-stock alert.'; END IF;
END;
$test$;
ROLLBACK;
