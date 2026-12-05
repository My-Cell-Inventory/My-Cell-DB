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
    unused BIGINT;
    protected_product BIGINT;
    supplier BIGINT;
    manual_receipt BIGINT;



BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu033-m', 'Test', 'Manager', 'hu033-m@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu033-o', 'Test', 'Owner', 'hu033-o@example.test', 'fixture-only') RETURNING user_id INTO owner_id;
    INSERT INTO stores.stores (name) VALUES ('HU-033 Store') RETURNING store_id INTO shop;
    INSERT INTO catalog.products (name) VALUES ('HU-033 Original') RETURNING product_id INTO original;
    INSERT INTO catalog.products (name) VALUES ('HU-033 Replacement') RETURNING product_id INTO replacement;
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

    INSERT INTO catalog.products (name) VALUES ('HU-033 Unused') RETURNING product_id INTO unused;
    DELETE FROM catalog.products WHERE product_id = unused;
    IF NOT FOUND THEN RAISE EXCEPTION 'Expected unused product deletion.'; END IF;

    INSERT INTO catalog.products (name) VALUES ('HU-033 Receipt-only Product') RETURNING product_id INTO protected_product;
    INSERT INTO inventory.suppliers (name) VALUES ('HU-033 Supplier') RETURNING supplier_id INTO supplier;
    INSERT INTO inventory.stock_receipts
        (receipt_type, store_id, supplier_id, document_number, document_date, registered_by_user_id)
    VALUES ('manual', shop, supplier, 'HU-033', CURRENT_DATE, actor) RETURNING receipt_id INTO manual_receipt;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (manual_receipt, original, 3, 60), (manual_receipt, protected_product, 1, 20);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (original, shop, 'receipt', 3, manual_receipt);
    INSERT INTO catalog.product_store_costs (product_id, store_id, average_cost)
    VALUES (original, shop, 45);

    BEGIN
        UPDATE inventory.stock_receipts SET voided_at = NOW() WHERE receipt_id = manual_receipt;
        RAISE EXCEPTION 'Expected incomplete void rejection.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    -- Simulate one failed transaction, after writing the void metadata.
    BEGIN
        UPDATE inventory.stock_receipts SET voided_at = NOW(), voided_by_user_id = actor, void_reason = 'Wrong receipt'
        WHERE receipt_id = manual_receipt;
        INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
        VALUES (original, shop, 'receipt_void', 3, manual_receipt);
        RAISE EXCEPTION 'Expected invalid compensation rejection.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    IF NOT EXISTS (SELECT FROM inventory.stock_receipt_history WHERE receipt_id = manual_receipt AND status = 'active')
       OR (SELECT quantity_on_hand FROM inventory.stock_balances WHERE product_id = original AND store_id = shop) IS DISTINCT FROM 6
    THEN RAISE EXCEPTION 'Failed compensation changed inventory or receipt status.'; END IF;

    UPDATE inventory.stock_receipts SET voided_at = NOW(), voided_by_user_id = actor, void_reason = 'Wrong receipt'
    WHERE receipt_id = manual_receipt AND voided_at IS NULL;
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (original, shop, 'receipt_void', -3, manual_receipt);
    -- Fixture replay result supplied by the application.
    UPDATE catalog.product_store_costs SET average_cost = 30 WHERE product_id = original AND store_id = shop;
    IF NOT EXISTS (SELECT FROM inventory.stock_receipt_history WHERE receipt_id = manual_receipt AND status = 'voided'
        AND supplier_id = supplier AND document_number = 'HU-033' AND store_id = shop AND receipt_total = 200)
       OR (SELECT quantity_on_hand FROM inventory.stock_balances WHERE product_id = original AND store_id = shop) IS DISTINCT FROM 3
       OR NOT EXISTS (SELECT FROM catalog.product_store_costs WHERE product_id = original AND store_id = shop AND average_cost = 30)
       OR NOT EXISTS (SELECT FROM sales.sale_lines WHERE sale_number = target_sale AND product_id = original AND unit_cost = 30)
    THEN RAISE EXCEPTION 'Unexpected history, balance or cost.'; END IF;

    BEGIN
        INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
        VALUES (original, shop, 'receipt_void', -3, manual_receipt);
        RAISE EXCEPTION 'Expected duplicate compensation rejection.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
    BEGIN
        DELETE FROM catalog.products WHERE product_id = protected_product;
        RAISE EXCEPTION 'Expected product history protection.';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    INSERT INTO inventory.stock_receipts
        (receipt_type, store_id, supplier_id, document_number, document_date, registered_by_user_id)
    VALUES ('manual', shop, supplier, 'HU-033', CURRENT_DATE, actor);
END;
$test$;
ROLLBACK;
