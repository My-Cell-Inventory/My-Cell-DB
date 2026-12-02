\set ON_ERROR_STOP on
BEGIN;

-- Outbound sources are introduced by later histories. Exercise signed balances in this fixture.
ALTER TABLE inventory.stock_movements DROP CONSTRAINT stock_movements_type_quantity_check;

DO $test$
DECLARE
    actor BIGINT;
    store_a BIGINT;
    store_b BIGINT;
    product_fixture BIGINT;
    uncosted_product BIGINT;
    untouched_product BIGINT;
    receipt_a BIGINT;
    receipt_b BIGINT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu014', 'Test', 'Owner', 'hu014@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-014 Store A') RETURNING store_id INTO store_a;
    INSERT INTO stores.stores (name) VALUES ('HU-014 Store B') RETURNING store_id INTO store_b;
    INSERT INTO catalog.products (name) VALUES ('HU-014 Product') RETURNING product_id INTO product_fixture;
    INSERT INTO catalog.products (name) VALUES ('HU-014 Uncosted') RETURNING product_id INTO uncosted_product;
    INSERT INTO catalog.products (name) VALUES ('HU-014 Untouched') RETURNING product_id INTO untouched_product;
    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', store_a, actor) RETURNING receipt_id INTO receipt_a;
    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', store_b, actor) RETURNING receipt_id INTO receipt_b;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (receipt_a, product_fixture, 10, 100), (receipt_b, product_fixture, 20, 200),
           (receipt_a, uncosted_product, 2, 50);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (product_fixture, store_a, 'receipt', 10, receipt_a),
           (product_fixture, store_a, 'test_outbound', -3, receipt_a),
           (product_fixture, store_b, 'receipt', 20, receipt_b),
           (product_fixture, store_b, 'test_outbound', -5, receipt_b),
           (uncosted_product, store_a, 'receipt', 2, receipt_a);
    INSERT INTO catalog.product_store_costs (product_id, store_id, average_cost)
    VALUES (product_fixture, store_a, 100), (product_fixture, store_b, 200);

    IF NOT EXISTS (
        SELECT 1 FROM inventory.operating_inventory WHERE store_id = store_a
          AND product_id = product_fixture AND quantity_on_hand = 7 AND average_cost = 100 AND inventory_value = 700
    ) OR NOT EXISTS (
        SELECT 1 FROM inventory.operating_inventory WHERE store_id = store_b
          AND product_id = product_fixture AND quantity_on_hand = 15 AND average_cost = 200 AND inventory_value = 3000
    ) OR NOT EXISTS (
        SELECT 1 FROM inventory.operating_inventory WHERE store_id = store_a
          AND product_id = uncosted_product AND quantity_on_hand = 2
          AND average_cost IS NULL AND inventory_value IS NULL
    ) OR EXISTS (
        SELECT 1 FROM inventory.operating_inventory WHERE product_id = untouched_product
    ) THEN
        RAISE EXCEPTION 'Unexpected inventory balance or valuation.';
    END IF;
END;
$test$;
ROLLBACK;
