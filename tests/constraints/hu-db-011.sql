\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    fixture_category_id BIGINT;
    fixture_product_id BIGINT;
    fixture_store_id BIGINT;
    other_store_id BIGINT;
    actor_id BIGINT;
    suggested_price NUMERIC;
    violated_constraint TEXT;
BEGIN
    INSERT INTO catalog.categories (name, margin) VALUES ('HU-011 Category', 20)
    RETURNING category_id INTO fixture_category_id;
    INSERT INTO catalog.products (name, category_id)
    VALUES ('HU-011 Product', fixture_category_id) RETURNING product_id INTO fixture_product_id;
    INSERT INTO stores.stores (name) VALUES ('HU-011 Store') RETURNING store_id INTO fixture_store_id;
    INSERT INTO stores.stores (name) VALUES ('HU-011 Other Store') RETURNING store_id INTO other_store_id;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu011', 'Test', 'Owner', 'hu011@example.test', 'fixture-only')
    RETURNING user_id INTO actor_id;

    INSERT INTO catalog.product_store_costs (product_id, store_id, average_cost)
    VALUES (fixture_product_id, fixture_store_id, 100), (fixture_product_id, other_store_id, 80);

    -- Calculate the reference value for the storage contract.
    SELECT c.average_cost * (1 + COALESCE(p.margin, g.margin) / 100)
    INTO STRICT suggested_price
    FROM catalog.products AS p
    JOIN catalog.categories AS g USING (category_id)
    JOIN catalog.product_store_costs AS c USING (product_id)
    WHERE p.product_id = fixture_product_id AND c.store_id = fixture_store_id;
    IF suggested_price IS DISTINCT FROM 120 THEN
        RAISE EXCEPTION 'Expected suggested price of 120, got %.', suggested_price;
    END IF;

    UPDATE catalog.products SET sale_price = 125 WHERE product_id = fixture_product_id;
    INSERT INTO catalog.price_margin_history (product_id, field, previous_value, new_value, changed_by_user_id)
    VALUES (fixture_product_id, 'sale_price', NULL, 125, actor_id);
    UPDATE catalog.categories SET margin = 25 WHERE category_id = fixture_category_id;
    INSERT INTO catalog.price_margin_history (category_id, field, previous_value, new_value, changed_by_user_id)
    VALUES (fixture_category_id, 'margin', 20, 25, actor_id);

    IF NOT EXISTS (SELECT 1 FROM catalog.price_margin_history WHERE product_id = fixture_product_id
                   AND field = 'sale_price' AND previous_value IS NULL AND new_value = 125
                   AND changed_by_user_id = actor_id AND changed_at = NOW())
       OR NOT EXISTS (SELECT 1 FROM catalog.price_margin_history WHERE category_id = fixture_category_id
                      AND field = 'margin' AND previous_value = 20 AND new_value = 25
                      AND changed_by_user_id = actor_id) THEN
        RAISE EXCEPTION 'Expected the recorded price and margin history.';
    END IF;

    BEGIN
        UPDATE catalog.products SET sale_price = 130 WHERE product_id = fixture_product_id;
        INSERT INTO catalog.price_margin_history
            (product_id, category_id, field, previous_value, new_value, changed_by_user_id)
        VALUES (fixture_product_id, fixture_category_id, 'sale_price', 125, 130, actor_id);
        RAISE EXCEPTION 'Expected rejection of two history targets.';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'price_margin_history_one_target' THEN RAISE; END IF;
    END;

    IF NOT EXISTS (SELECT 1 FROM catalog.products WHERE product_id = fixture_product_id AND sale_price = 125)
       OR EXISTS (SELECT 1 FROM catalog.price_margin_history WHERE product_id = fixture_product_id AND new_value = 130) THEN
        RAISE EXCEPTION 'The rejected history must roll back the price change.';
    END IF;

    BEGIN
        INSERT INTO catalog.price_margin_history (category_id, field, new_value, changed_by_user_id)
        VALUES (fixture_category_id, 'sale_price', 130, actor_id);
        RAISE EXCEPTION 'Expected rejection of a category sale price.';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'price_margin_history_field_check' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO catalog.product_store_costs (product_id, store_id, average_cost)
        VALUES (fixture_product_id, fixture_store_id, 120);
        RAISE EXCEPTION 'Expected rejection of a duplicate product and store cost.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;
END;
$test$;

ROLLBACK;
