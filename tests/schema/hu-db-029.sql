\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    actor BIGINT;

    shop BIGINT;
    original BIGINT;
    replacement BIGINT;
    payment SMALLINT;
    receipt BIGINT;
    target_sale BIGINT;
    other_shop BIGINT;
    other_receipt BIGINT;
    count_id BIGINT;
    first_page inventory.product_kardex%ROWTYPE;
    next_quantities INTEGER[];
    next_balances BIGINT[];



BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu029-m', 'Test', 'Manager', 'hu029-m@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-029 Store') RETURNING store_id INTO shop;
    INSERT INTO catalog.products (name) VALUES ('HU-029 Original') RETURNING product_id INTO original;
    INSERT INTO catalog.products (name) VALUES ('HU-029 Replacement') RETURNING product_id INTO replacement;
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

    INSERT INTO stores.stores (name) VALUES ('HU-029 Other Store') RETURNING store_id INTO other_shop;
    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', other_shop, actor) RETURNING receipt_id INTO other_receipt;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (other_receipt, original, 10, 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (original, other_shop, 'receipt', 10, other_receipt);

    UPDATE sales.sales SET voided_at = NOW(), voided_by_user_id = actor, void_reason = 'Fixture void'
    WHERE sale_number = target_sale;
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
    VALUES (original, shop, 'sale_void', 2, target_sale);

    SELECT * INTO STRICT first_page FROM inventory.product_kardex
    WHERE store_id = shop AND product_id = original
    ORDER BY recorded_at, movement_id LIMIT 1;
    SELECT array_agg(quantity ORDER BY recorded_at, movement_id),
           array_agg(running_quantity ORDER BY recorded_at, movement_id)
    INTO next_quantities, next_balances
    FROM (
        SELECT * FROM inventory.product_kardex
        WHERE store_id = shop AND product_id = original
          AND (recorded_at, movement_id) > (first_page.recorded_at, first_page.movement_id)
        ORDER BY recorded_at, movement_id LIMIT 2
    ) AS next_page;
    IF first_page.receipt_id IS DISTINCT FROM receipt OR first_page.running_quantity IS DISTINCT FROM 5
       OR next_quantities IS DISTINCT FROM ARRAY[-2, 2] OR next_balances IS DISTINCT FROM ARRAY[3, 5]::bigint[]
       OR (SELECT COUNT(DISTINCT recorded_at) FROM inventory.product_kardex
           WHERE store_id = shop AND product_id = original) <> 1
       OR (SELECT COUNT(*) FROM inventory.product_kardex WHERE store_id = shop AND product_id = original) <> 3
       OR (SELECT COUNT(*) FROM inventory.product_kardex WHERE store_id = shop AND sale_number = target_sale) <> 2
    THEN RAISE EXCEPTION 'Unexpected Kardex origins, balances or pagination.'; END IF;

    INSERT INTO stock_control.physical_inventories (store_id, count_date, created_by_user_id)
    VALUES (shop, CURRENT_DATE, actor) RETURNING physical_inventory_id INTO count_id;
    INSERT INTO stock_control.physical_inventory_lines
        (physical_inventory_id, product_id, system_quantity, counted_quantity, unit_cost)
    VALUES (count_id, original, 10, 8, 100), (count_id, replacement, 10, 12, 100);

    IF NOT EXISTS (SELECT FROM stock_control.physical_inventory_differences
                   WHERE physical_inventory_id = count_id AND product_id = original
                     AND shortage_quantity = 2 AND surplus_quantity = 0)
       OR NOT EXISTS (SELECT FROM stock_control.physical_inventory_differences
                      WHERE physical_inventory_id = count_id AND product_id = replacement
                        AND shortage_quantity = 0 AND surplus_quantity = 2)
    THEN RAISE EXCEPTION 'Unexpected physical count differences.'; END IF;

    BEGIN
        UPDATE stock_control.physical_inventory_lines SET counted_quantity = -1
        WHERE physical_inventory_id = count_id AND product_id = original;
        RAISE EXCEPTION 'Expected rejection of negative count.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO stock_control.physical_inventory_lines VALUES (count_id, -1, 10, 10, 100);
        RAISE EXCEPTION 'Expected rejection of unknown product.';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO stock_control.physical_inventory_lines VALUES (count_id, original, 10, 10, 100);
        RAISE EXCEPTION 'Expected rejection of a duplicate line.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
END;
$test$;
ROLLBACK;
