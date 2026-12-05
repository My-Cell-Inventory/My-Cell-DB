\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    actor BIGINT;
    shop BIGINT;
    item BIGINT;
    payment SMALLINT;
    receipt BIGINT;
    target_sale BIGINT;
    fail_cash BOOLEAN;
    failed_constraint TEXT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu021', 'Test', 'Owner', 'hu021@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-021 Store') RETURNING store_id INTO shop;
    INSERT INTO catalog.products (name, sale_price, warranty_days)
    VALUES ('HU-021 Product', 50, 30) RETURNING product_id INTO item;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';
    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', shop, actor) RETURNING receipt_id INTO receipt;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (receipt, item, 5, 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (item, shop, 'receipt', 5, receipt);
    INSERT INTO sales.sales (store_id, user_id, payment_method_id)
    VALUES (shop, actor, payment) RETURNING sale_number INTO target_sale;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (target_sale, item, 2, 50, 30, DATE '2030-01-01');
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
    VALUES (item, shop, 'sale', -2, target_sale);
    INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, sale_number, recorded_by_user_id)
    VALUES (shop, 'income', 100, payment, target_sale, actor);

    BEGIN
        UPDATE sales.sales SET voided_at = NOW() WHERE sale_number = target_sale;
        RAISE EXCEPTION 'Expected incomplete void metadata to be rejected.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    -- Simulate the application transaction, first with an invalid cash adjustment.
    FOREACH fail_cash IN ARRAY ARRAY[TRUE, FALSE] LOOP
        BEGIN
            UPDATE sales.sales SET voided_at = NOW(), voided_by_user_id = actor, void_reason = 'Wrong receipt'
            WHERE sale_number = target_sale AND voided_at IS NULL;
            IF NOT FOUND THEN RAISE EXCEPTION 'Expected an active sale.'; END IF;
            INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
            VALUES (item, shop, 'sale_void', 2, target_sale);
            INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, sale_number, recorded_by_user_id)
            VALUES (shop, 'expense', CASE WHEN fail_cash THEN 0 ELSE 100 END, payment, target_sale, actor);
            IF fail_cash THEN RAISE EXCEPTION 'Expected cash adjustment to fail.'; END IF;
        EXCEPTION WHEN check_violation THEN
            GET STACKED DIAGNOSTICS failed_constraint = CONSTRAINT_NAME;
            IF NOT fail_cash OR failed_constraint <> 'cash_movements_amount_check' THEN RAISE; END IF;
        END;
        IF fail_cash AND (
            NOT EXISTS (SELECT FROM sales.sales WHERE sale_number = target_sale AND voided_at IS NULL)
            OR EXISTS (SELECT FROM inventory.stock_movements WHERE sale_number = target_sale AND movement_type = 'sale_void')
            OR EXISTS (SELECT FROM sales.cash_movements WHERE sale_number = target_sale AND movement_type = 'expense')
            OR (SELECT quantity_on_hand FROM inventory.stock_balances WHERE product_id = item AND store_id = shop) IS DISTINCT FROM 3
        ) THEN RAISE EXCEPTION 'Failed cash adjustment left partial changes.'; END IF;
    END LOOP;

    IF NOT EXISTS (
        SELECT FROM sales.sales JOIN sales.sale_lines USING (sale_number)
        WHERE sale_number = target_sale AND voided_at IS NOT NULL AND voided_by_user_id = actor
          AND void_reason = 'Wrong receipt' AND quantity = 2 AND unit_price = 50 AND unit_cost = 30
          AND warranty_expires_on = DATE '2030-01-01'
    ) OR (SELECT quantity_on_hand FROM inventory.stock_balances WHERE product_id = item AND store_id = shop) IS DISTINCT FROM 5
      OR (SELECT SUM(CASE WHEN movement_type = 'income' THEN amount ELSE -amount END)
          FROM sales.cash_movements WHERE sale_number = target_sale) IS DISTINCT FROM 0
    THEN RAISE EXCEPTION 'Expected preserved receipt, restored stock and net cash of zero.'; END IF;

    UPDATE sales.sales SET void_reason = 'Retry' WHERE sale_number = target_sale AND voided_at IS NULL;
    IF FOUND THEN RAISE EXCEPTION 'A retry modified a voided sale.'; END IF;

    BEGIN
        INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
        VALUES (item, shop, 'sale_void', 2, target_sale);
        RAISE EXCEPTION 'Expected duplicate stock compensation rejection.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, sale_number, recorded_by_user_id)
        VALUES (shop, 'expense', 100, payment, target_sale, actor);
        RAISE EXCEPTION 'Expected duplicate cash compensation rejection.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
END;
$test$;
ROLLBACK;
