\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    actor BIGINT;
    local_id BIGINT;
    known_id BIGINT;
    reused_id BIGINT;
    new_id BIGINT;
    vendor_id BIGINT;
    load_id BIGINT;
    failed_vendor BIGINT;
    failed_product BIGINT;
    failed_load BIGINT;
    failed_case TEXT;
    rejected_constraint TEXT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu015', 'Test', 'Owner', 'hu015@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-015 Store') RETURNING store_id INTO local_id;
    INSERT INTO catalog.products (name, sale_price)
    VALUES ('HU-015 Black Case', 150) RETURNING product_id INTO known_id;

    SELECT product_id INTO STRICT reused_id FROM catalog.products
    WHERE catalog.normalize_product_name(name) = catalog.normalize_product_name(' hu-015 black  case ');
    INSERT INTO catalog.products (name) VALUES ('HU-015 New Case') RETURNING product_id INTO new_id;
    INSERT INTO inventory.suppliers (name) VALUES ('HU-015 Supplier') RETURNING supplier_id INTO vendor_id;
    INSERT INTO inventory.stock_receipts (receipt_type, supplier_id, store_id, document_number, registered_by_user_id)
    VALUES ('manual', vendor_id, local_id, 'HU015-OK', actor) RETURNING receipt_id INTO load_id;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (load_id, reused_id, 3, 100), (load_id, new_id, 5, 200);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, recorded_at, receipt_id)
    SELECT l.product_id, r.store_id, 'receipt', l.quantity, r.registered_at, r.receipt_id
    FROM inventory.stock_receipt_lines AS l JOIN inventory.stock_receipts AS r USING (receipt_id)
    WHERE r.receipt_id = load_id;
    INSERT INTO catalog.product_store_costs (product_id, store_id, average_cost)
    VALUES (reused_id, local_id, 100), (new_id, local_id, 200);

    IF reused_id <> known_id
       OR NOT EXISTS (SELECT FROM catalog.products WHERE product_id = new_id AND sale_price IS NULL)
       OR NOT EXISTS (SELECT FROM inventory.stock_balances WHERE store_id = local_id AND product_id = reused_id AND quantity_on_hand = 3)
       OR NOT EXISTS (SELECT FROM inventory.stock_balances WHERE store_id = local_id AND product_id = new_id AND quantity_on_hand = 5)
       OR NOT EXISTS (SELECT FROM inventory.stock_receipt_totals WHERE receipt_id = load_id AND receipt_total = 1300) THEN
        RAISE EXCEPTION 'Expected product reuse, a pending new product, and correct stock and total.';
    END IF;

    FOREACH failed_case IN ARRAY ARRAY['duplicate', 'quantity', 'cost'] LOOP
        BEGIN
            INSERT INTO inventory.suppliers (name) VALUES ('HU-015 Failed Supplier') RETURNING supplier_id INTO failed_vendor;
            INSERT INTO catalog.products (name) VALUES ('HU-015 Failed Product') RETURNING product_id INTO failed_product;
            INSERT INTO inventory.stock_receipts (receipt_type, supplier_id, store_id, document_number, registered_by_user_id)
            VALUES ('manual', failed_vendor, local_id, 'HU015-FAIL', actor) RETURNING receipt_id INTO failed_load;
            INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
            VALUES (failed_load, failed_product, 1, 50);
            INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
            VALUES (failed_product, local_id, 'receipt', 1, failed_load);
            INSERT INTO catalog.product_store_costs (product_id, store_id, average_cost)
            VALUES (failed_product, local_id, 50);

            IF failed_case = 'duplicate' THEN
                INSERT INTO catalog.products (name) VALUES (' hu-015 failed  product ');
            ELSE
                INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
                VALUES (failed_load, known_id, CASE WHEN failed_case = 'quantity' THEN 0 ELSE 1 END,
                                             CASE WHEN failed_case = 'cost' THEN 0 ELSE 100 END);
            END IF;
            RAISE EXCEPTION 'The invalid last row should have been rejected.';
        EXCEPTION WHEN unique_violation OR check_violation THEN
            GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
            IF (failed_case = 'duplicate' AND rejected_constraint <> 'products_normalized_name_key')
               OR (failed_case = 'quantity' AND rejected_constraint <> 'stock_receipt_lines_quantity_check')
               OR (failed_case = 'cost' AND rejected_constraint <> 'stock_receipt_lines_unit_cost_check') THEN
                RAISE;
            END IF;
        END;

        IF EXISTS (SELECT FROM inventory.suppliers WHERE supplier_id = failed_vendor)
           OR EXISTS (SELECT FROM catalog.products WHERE product_id = failed_product)
           OR EXISTS (SELECT FROM inventory.stock_receipts WHERE receipt_id = failed_load)
           OR EXISTS (SELECT FROM inventory.stock_receipt_lines WHERE receipt_id = failed_load)
           OR EXISTS (SELECT FROM inventory.stock_movements WHERE receipt_id = failed_load)
           OR EXISTS (SELECT FROM catalog.product_store_costs WHERE product_id = failed_product) THEN
            RAISE EXCEPTION 'The rejected operation left partial data for case %.', failed_case;
        END IF;
    END LOOP;
END;
$test$;
ROLLBACK;
