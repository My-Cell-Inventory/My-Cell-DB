\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    actor BIGINT;
    shop BIGINT;
    item BIGINT;
    other_item BIGINT;
    payment SMALLINT;
    target_sale BIGINT;
    claim BIGINT;
    caught TEXT;
    remaining BIGINT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu023', 'Test', 'Manager', 'hu023@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-023 Store') RETURNING store_id INTO shop;
    INSERT INTO catalog.products (name) VALUES ('HU-023 Sold Product') RETURNING product_id INTO item;
    INSERT INTO catalog.products (name) VALUES ('HU-023 Other Product') RETURNING product_id INTO other_item;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';
    INSERT INTO sales.sales (store_id, user_id, payment_method_id, sold_at)
    VALUES (shop, actor, payment, '2026-01-02 05:00:00+00') RETURNING sale_number INTO target_sale;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (target_sale, item, 3, 50, 30, DATE '2026-02-01');

    INSERT INTO after_sales.claims (claim_type, sale_number, returned_product_id, quantity, recorded_by_user_id)
    VALUES ('warranty', target_sale, item, 1, actor) RETURNING after_sales_id INTO claim;

    SELECT l.quantity - COALESCE(SUM(c.quantity), 0) INTO STRICT remaining
    FROM sales.sale_lines AS l
    JOIN sales.sales AS s USING (sale_number)
    LEFT JOIN after_sales.claims AS c ON c.sale_number = l.sale_number
        AND c.returned_product_id = l.product_id AND c.deleted_at IS NULL
    WHERE l.sale_number = target_sale AND l.product_id = item AND s.store_id = shop
      AND (s.sold_at AT TIME ZONE 'America/Bogota')::date = DATE '2026-01-02'
      AND l.warranty_expires_on = DATE '2026-02-01'
    GROUP BY l.quantity;
    IF remaining IS DISTINCT FROM 2 THEN RAISE EXCEPTION 'Expected two claimable units.'; END IF;

    BEGIN
        INSERT INTO after_sales.claims (claim_type, sale_number, returned_product_id, quantity, recorded_by_user_id)
        VALUES ('exchange', target_sale, other_item, 1, actor);
        RAISE EXCEPTION 'Expected rejection of a product absent from the receipt.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS caught = CONSTRAINT_NAME;
        IF caught <> 'claims_sale_line_fkey' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO after_sales.claims (claim_type, sale_number, returned_product_id, quantity, recorded_by_user_id)
        VALUES ('exchange', target_sale, item, 0, actor);
        RAISE EXCEPTION 'Expected rejection of zero quantity.';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS caught = CONSTRAINT_NAME;
        IF caught <> 'claims_quantity_check' THEN RAISE; END IF;
    END;

    INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, after_sales_id, recorded_by_user_id)
    VALUES (shop, 'expense', 5, payment, claim, actor);
    BEGIN
        INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, after_sales_id, recorded_by_user_id)
        VALUES (shop, 'expense', 5, payment, -1, actor);
        RAISE EXCEPTION 'Expected rejection of an unknown claim.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS caught = CONSTRAINT_NAME;
        IF caught <> 'cash_movements_after_sales_fkey' THEN RAISE; END IF;
    END;

    IF NOT EXISTS (
        SELECT FROM pg_constraint
        WHERE conrelid = 'inventory.stock_movements'::regclass
          AND confrelid = 'after_sales.claims'::regclass
          AND conname = 'stock_movements_after_sales_fkey' AND convalidated
    ) THEN RAISE EXCEPTION 'Expected validated stock movement claim reference.'; END IF;
END;
$test$;
ROLLBACK;
