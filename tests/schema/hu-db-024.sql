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
    delta INTEGER;
    scenario TEXT;
    expected_constraint TEXT;
    stock_before BIGINT;
    claims_before BIGINT;
    cash_before BIGINT;
    stock_rows_before BIGINT;
    alerts_before BIGINT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu024-m', 'Test', 'Manager', 'hu024-m@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu024-o', 'Test', 'Owner', 'hu024-o@example.test', 'fixture-only') RETURNING user_id INTO owner_id;
    INSERT INTO stores.stores (name) VALUES ('HU-024 Store') RETURNING store_id INTO shop;
    INSERT INTO catalog.products (name) VALUES ('HU-024 Original') RETURNING product_id INTO original;
    INSERT INTO catalog.products (name) VALUES ('HU-024 Replacement') RETURNING product_id INTO replacement;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';

    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', shop, actor) RETURNING receipt_id INTO receipt;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (receipt, replacement, 3, 30), (receipt, original, 5, 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (replacement, shop, 'receipt', 3, receipt), (original, shop, 'receipt', 5, receipt);
    INSERT INTO sales.sales (store_id, user_id, payment_method_id)
    VALUES (shop, actor, payment) RETURNING sale_number INTO target_sale;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (target_sale, original, 5, 50, 30, CURRENT_DATE + 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
    VALUES (original, shop, 'sale', -5, target_sale);

    -- Simulate the application transaction with the same tables and constraints.
    FOREACH scenario IN ARRAY ARRAY['cash_failure', 'more_expensive', 'cheaper', 'same_price', 'no_stock'] LOOP
        delta := CASE scenario WHEN 'cheaper' THEN -10 WHEN 'same_price' THEN 0 ELSE 10 END;
        SELECT quantity_on_hand INTO STRICT stock_before FROM inventory.stock_balances WHERE store_id = shop AND product_id = replacement;
        SELECT count(*) INTO claims_before FROM after_sales.claims WHERE sale_number = target_sale;
        SELECT count(*) INTO stock_rows_before FROM inventory.stock_movements WHERE store_id = shop;
        SELECT count(*) INTO cash_before FROM sales.cash_movements WHERE store_id = shop;
        SELECT count(*) INTO alerts_before FROM audit.notifications WHERE store_id = shop;

        BEGIN
            IF stock_before <= 0 THEN
                RAISE EXCEPTION USING ERRCODE = 'P0024', MESSAGE = 'No replacement stock';
            END IF;
            INSERT INTO after_sales.claims (
                claim_type, sale_number, returned_product_id, quantity, returned_condition,
                delivered_product_id, delivered_unit_price, recorded_by_user_id
            ) VALUES ('exchange', target_sale, original, 1, 'good', replacement, 50 + delta, actor)
            RETURNING after_sales_id INTO claim;

            INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, after_sales_id)
            VALUES (original, shop, 'exchange_return', 1, claim),
                   (replacement, shop, 'exchange_delivery', -1, claim);
            IF delta <> 0 THEN
                INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, after_sales_id, recorded_by_user_id)
                VALUES (shop, CASE WHEN delta > 0 THEN 'income' ELSE 'expense' END,
                        CASE WHEN scenario = 'cash_failure' THEN 0 ELSE abs(delta) END, payment, claim, actor);
            END IF;

            INSERT INTO audit.notifications (notification_type_id, store_id, message)
            SELECT notification_type_id, shop, 'Exchange ' || claim
            FROM audit.notification_types WHERE code = 'exchange_approved' RETURNING notification_id INTO alert;
            INSERT INTO audit.notification_recipients (notification_id, user_id) VALUES (alert, owner_id);

            IF scenario IN ('cash_failure', 'no_stock') THEN RAISE EXCEPTION 'Expected a rejected exchange.'; END IF;
        EXCEPTION
            WHEN check_violation THEN
                GET STACKED DIAGNOSTICS expected_constraint = CONSTRAINT_NAME;
                IF scenario <> 'cash_failure' OR expected_constraint <> 'cash_movements_amount_check' THEN RAISE; END IF;
            WHEN SQLSTATE 'P0024' THEN
                IF scenario <> 'no_stock' THEN RAISE; END IF;
        END;

        IF scenario IN ('cash_failure', 'no_stock') THEN
            IF (SELECT count(*) FROM after_sales.claims WHERE sale_number = target_sale) <> claims_before
               OR (SELECT count(*) FROM inventory.stock_movements WHERE store_id = shop) <> stock_rows_before
               OR (SELECT count(*) FROM sales.cash_movements WHERE store_id = shop) <> cash_before
               OR (SELECT count(*) FROM audit.notifications WHERE store_id = shop) <> alerts_before
            THEN RAISE EXCEPTION 'Rejected exchange left partial records: %.', scenario; END IF;
        ELSE
            IF (SELECT quantity_on_hand FROM inventory.stock_balances WHERE store_id = shop AND product_id = replacement)
                    IS DISTINCT FROM stock_before - 1
               OR (SELECT quantity_on_hand FROM inventory.stock_balances WHERE store_id = shop AND product_id = original)
                    IS DISTINCT FROM claims_before + 1
               OR (SELECT count(*) FROM after_sales.claims WHERE sale_number = target_sale) <> claims_before + 1
               OR (SELECT count(*) FROM sales.cash_movements WHERE after_sales_id = claim) <> (CASE WHEN delta = 0 THEN 0 ELSE 1 END)
               OR (delta <> 0 AND NOT EXISTS (
                   SELECT FROM sales.cash_movements WHERE after_sales_id = claim AND amount = abs(delta)
                     AND movement_type = CASE WHEN delta > 0 THEN 'income' ELSE 'expense' END
               ))
               OR NOT EXISTS (
                   SELECT FROM audit.notification_recipients WHERE notification_id = alert AND user_id = owner_id
               )
            THEN RAISE EXCEPTION 'Unexpected persisted exchange: %.', scenario; END IF;
        END IF;
    END LOOP;
END;
$test$;
ROLLBACK;
