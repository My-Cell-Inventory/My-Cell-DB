\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    actor BIGINT;
    store_a BIGINT;
    store_b BIGINT;
    product BIGINT;
    initial_a BIGINT;
    initial_b BIGINT;
    rejected_constraint TEXT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu013', 'Test', 'Owner', 'hu013@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-013 Store A') RETURNING store_id INTO store_a;
    INSERT INTO stores.stores (name) VALUES ('HU-013 Store B') RETURNING store_id INTO store_b;
    INSERT INTO catalog.products (name) VALUES ('HU-013 Product') RETURNING product_id INTO product;

    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', store_a, actor) RETURNING receipt_id INTO initial_a;
    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', store_b, actor) RETURNING receipt_id INTO initial_b;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (initial_a, product, 10, 100), (initial_b, product, 20, 200);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, recorded_at, receipt_id)
    SELECT product, r.store_id, 'receipt', l.quantity, r.registered_at, r.receipt_id
    FROM inventory.stock_receipts AS r JOIN inventory.stock_receipt_lines AS l USING (receipt_id)
    WHERE r.receipt_id IN (initial_a, initial_b);

    IF NOT EXISTS (SELECT 1 FROM inventory.stock_balances WHERE product_id = product AND store_id = store_a AND quantity_on_hand = 10)
       OR NOT EXISTS (SELECT 1 FROM inventory.stock_balances WHERE product_id = product AND store_id = store_b AND quantity_on_hand = 20) THEN
        RAISE EXCEPTION 'Expected independent initial balances.';
    END IF;

    BEGIN
        INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
        VALUES ('initial', store_a, actor);
        RAISE EXCEPTION 'Expected duplicate active initial stock rejection.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'stock_receipts_one_active_initial_per_store' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
        VALUES ('manual', store_a, actor);
        RAISE EXCEPTION 'Expected manual receipt without supplier rejection.';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'stock_receipts_type_check' THEN RAISE; END IF;
    END;
END;
$test$;
ROLLBACK;
