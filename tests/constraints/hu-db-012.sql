\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    actor_id BIGINT;
    fixture_store_id BIGINT;
    fixture_product_id BIGINT;
    fixture_supplier_id BIGINT;
    load_id BIGINT;
    failed_load_id BIGINT;
    incoming_cost INTEGER;
    posting_time TIMESTAMPTZ;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu012', 'Test', 'Owner', 'hu012@example.test', 'fixture-only') RETURNING user_id INTO actor_id;
    INSERT INTO stores.stores (name) VALUES ('HU-012 Store') RETURNING store_id INTO fixture_store_id;
    INSERT INTO catalog.products (name) VALUES ('HU-012 Product') RETURNING product_id INTO fixture_product_id;
    INSERT INTO inventory.suppliers (name) VALUES (U&'Pr\00F3veedor  Uno') RETURNING supplier_id INTO fixture_supplier_id;

    FOREACH incoming_cost IN ARRAY ARRAY[100, 200] LOOP
        INSERT INTO inventory.stock_receipts
            (receipt_type, supplier_id, store_id, document_number, document_date, registered_by_user_id)
        VALUES ('manual', fixture_supplier_id, fixture_store_id, incoming_cost::text, DATE '2025-01-01', actor_id)
        RETURNING receipt_id, registered_at INTO load_id, posting_time;
        INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
        VALUES (load_id, fixture_product_id, 10, incoming_cost);
        INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, recorded_at, receipt_id)
        VALUES (fixture_product_id, fixture_store_id, 'receipt', 10, posting_time, load_id);
    END LOOP;

    -- Reference posting calculation for this fixture, where all movements are receipts.
    INSERT INTO catalog.product_store_costs (product_id, store_id, average_cost, updated_at)
    SELECT fixture_product_id, fixture_store_id, SUM(l.quantity * l.unit_cost) / SUM(l.quantity), MAX(m.recorded_at)
    FROM inventory.stock_receipt_lines AS l
    JOIN inventory.stock_movements AS m USING (receipt_id, product_id)
    WHERE m.product_id = fixture_product_id AND m.store_id = fixture_store_id;

    IF NOT EXISTS (SELECT 1 FROM inventory.stock_balances WHERE product_id = fixture_product_id
                   AND store_id = fixture_store_id AND quantity_on_hand = 20)
       OR NOT EXISTS (SELECT 1 FROM catalog.product_store_costs WHERE product_id = fixture_product_id
                      AND store_id = fixture_store_id AND average_cost = 150 AND updated_at = posting_time)
       OR NOT EXISTS (SELECT 1 FROM inventory.stock_receipt_totals WHERE receipt_id = load_id
                      AND receipt_total = 2000 AND registered_at = posting_time AND document_date = DATE '2025-01-01') THEN
        RAISE EXCEPTION 'Expected receipt, total, on-hand stock and average cost.';
    END IF;

    BEGIN
        INSERT INTO inventory.suppliers (name) VALUES (' proveedor uno ');
        RAISE EXCEPTION 'Expected rejection of a normalized supplier duplicate.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO inventory.stock_receipts (receipt_type, supplier_id, store_id, document_number, registered_by_user_id)
        VALUES ('manual', fixture_supplier_id, fixture_store_id, '200', actor_id);
        RAISE EXCEPTION 'Expected rejection of a duplicate active document.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    INSERT INTO inventory.stock_receipts (receipt_type, supplier_id, store_id, document_date, registered_by_user_id)
    VALUES ('manual', fixture_supplier_id, fixture_store_id, DATE '2025-02-01', actor_id),
           ('manual', fixture_supplier_id, fixture_store_id, DATE '2025-02-01', actor_id);

    BEGIN
        INSERT INTO inventory.stock_receipts (receipt_type, supplier_id, store_id, document_number, registered_by_user_id)
        VALUES ('manual', fixture_supplier_id, fixture_store_id, 'bad-line', actor_id)
        RETURNING receipt_id INTO failed_load_id;
        INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
        VALUES (failed_load_id, fixture_product_id, 0, 100);
        RAISE EXCEPTION 'Expected rejection of a nonpositive quantity.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    IF EXISTS (SELECT 1 FROM inventory.stock_receipts WHERE receipt_id = failed_load_id) THEN
        RAISE EXCEPTION 'Expected the receipt header to roll back with the failed line.';
    END IF;

    BEGIN
        INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
        SELECT receipt_id, fixture_product_id, 1, 0 FROM inventory.stock_receipts
        WHERE supplier_id = fixture_supplier_id AND document_number IS NULL LIMIT 1;
        RAISE EXCEPTION 'Expected rejection of a nonpositive cost.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id, sale_number)
        VALUES (fixture_product_id, fixture_store_id, 'receipt', 1, load_id, 99);
        RAISE EXCEPTION 'Expected rejection of two sources.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
        VALUES (fixture_product_id, fixture_store_id, 'receipt', 1, 99);
        RAISE EXCEPTION 'Expected rejection of a future source.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END;
$test$;
ROLLBACK;
