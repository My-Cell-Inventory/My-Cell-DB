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
    claim BIGINT;
    alert BIGINT;
    scenario TEXT;
    failed_constraint TEXT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu025-m', 'Test', 'Manager', 'hu025-m@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu025-o', 'Test', 'Owner', 'hu025-o@example.test', 'fixture-only') RETURNING user_id INTO owner_id;
    INSERT INTO stores.stores (name) VALUES ('HU-025 Store') RETURNING store_id INTO shop;
    INSERT INTO catalog.products (name) VALUES ('HU-025 Original') RETURNING product_id INTO original;
    INSERT INTO catalog.products (name) VALUES ('HU-025 Replacement') RETURNING product_id INTO replacement;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';

    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', shop, actor) RETURNING receipt_id INTO receipt;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (receipt, replacement, 2, 30), (receipt, original, 5, 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (replacement, shop, 'receipt', 2, receipt), (original, shop, 'receipt', 5, receipt);
    INSERT INTO sales.sales (store_id, user_id, payment_method_id)
    VALUES (shop, actor, payment) RETURNING sale_number INTO target_sale;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (target_sale, original, 2, 50, 30, CURRENT_DATE + 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
    VALUES (original, shop, 'sale', -2, target_sale);

    -- Simulate the transaction that FastAPI will coordinate.
    FOREACH scenario IN ARRAY ARRAY['invalid_delivery', 'with_replacement', 'without_replacement'] LOOP
        BEGIN
            INSERT INTO after_sales.claims (
                claim_type, sale_number, returned_product_id, quantity, defect_description,
                delivered_product_id, recorded_by_user_id
            ) VALUES ('warranty', target_sale, original, 1, 'Factory defect',
                      CASE WHEN scenario <> 'without_replacement' THEN replacement END, actor)
            RETURNING after_sales_id INTO claim;

            IF scenario <> 'without_replacement' THEN
                INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, after_sales_id)
                VALUES (replacement, shop, 'warranty_delivery',
                        CASE WHEN scenario = 'invalid_delivery' THEN 1 ELSE -1 END, claim);
            END IF;

            INSERT INTO audit.notifications (notification_type_id, store_id, message)
            SELECT notification_type_id, shop, 'Warranty ' || claim
            FROM audit.notification_types WHERE code = 'warranty_registered' RETURNING notification_id INTO STRICT alert;
            INSERT INTO audit.notification_recipients (notification_id, user_id) VALUES (alert, owner_id);
            IF scenario = 'invalid_delivery' THEN RAISE EXCEPTION 'Expected stock movement rejection.'; END IF;
        EXCEPTION WHEN check_violation THEN
            GET STACKED DIAGNOSTICS failed_constraint = CONSTRAINT_NAME;
            IF scenario <> 'invalid_delivery' OR failed_constraint <> 'stock_movements_type_quantity_check' THEN RAISE; END IF;
        END;

        IF scenario = 'invalid_delivery' AND (
            EXISTS (SELECT FROM after_sales.claims WHERE sale_number = target_sale)
            OR EXISTS (SELECT FROM inventory.stock_movements WHERE store_id = shop AND after_sales_id IS NOT NULL)
            OR EXISTS (SELECT FROM audit.notifications WHERE store_id = shop)
        ) THEN RAISE EXCEPTION 'Failed delivery left partial records.'; END IF;
    END LOOP;

    IF (SELECT count(*) FROM after_sales.claims
        WHERE sale_number = target_sale AND claim_type = 'warranty' AND defect_description = 'Factory defect') <> 2
       OR (SELECT count(*) FROM inventory.stock_movements WHERE store_id = shop AND after_sales_id IS NOT NULL) <> 1
       OR NOT EXISTS (
           SELECT FROM inventory.stock_movements AS m JOIN after_sales.claims AS c USING (after_sales_id)
           WHERE c.sale_number = target_sale AND c.delivered_product_id = replacement
             AND m.product_id = replacement AND m.movement_type = 'warranty_delivery' AND m.quantity = -1
       )
       OR (SELECT quantity_on_hand FROM inventory.stock_balances WHERE store_id = shop AND product_id = original) IS DISTINCT FROM 3
       OR (SELECT quantity_on_hand FROM inventory.stock_balances WHERE store_id = shop AND product_id = replacement) IS DISTINCT FROM 1
       OR EXISTS (SELECT FROM sales.cash_movements WHERE store_id = shop)
       OR (SELECT count(*) FROM audit.notification_recipients AS r
           JOIN audit.notifications AS n USING (notification_id)
           JOIN audit.notification_types AS t USING (notification_type_id)
           WHERE n.store_id = shop AND r.user_id = owner_id AND t.code = 'warranty_registered') <> 2
    THEN RAISE EXCEPTION 'Unexpected warranty, stock, cash or alert.'; END IF;
END;
$test$;
ROLLBACK;
