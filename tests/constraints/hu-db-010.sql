\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    fixture_category_id BIGINT;
    fixture_product_id BIGINT;
    other_product_id BIGINT;
    violated_constraint TEXT;
BEGIN
    INSERT INTO catalog.categories (name) VALUES ('HU-010 Cases') RETURNING category_id INTO fixture_category_id;
    INSERT INTO catalog.products (name, category_id)
    VALUES (U&'F\00FAnda  Negra', fixture_category_id) RETURNING product_id INTO fixture_product_id;

    IF NOT EXISTS (SELECT 1 FROM catalog.products WHERE product_id = fixture_product_id
                   AND category_id = fixture_category_id AND sale_price IS NULL
                   AND minimum_stock = 0 AND warranty_days = 0) THEN
        RAISE EXCEPTION 'Expected a pending product with default stock and warranty values.';
    END IF;

    BEGIN
        INSERT INTO catalog.products (name) VALUES (' funda negra ');
        RAISE EXCEPTION 'Expected rejection of a normalized duplicate.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'products_normalized_name_key' THEN RAISE; END IF;
    END;

    IF catalog.normalize_product_name(U&'  FU\0301NDA\00A0NEGRA  ') <> 'funda negra' THEN
        RAISE EXCEPTION 'Expected canonical normalization of decomposed accents and Unicode spaces.';
    END IF;

    INSERT INTO catalog.products (name) VALUES ('Blue Case') RETURNING product_id INTO other_product_id;
    UPDATE catalog.products SET is_active = FALSE WHERE product_id = fixture_product_id;
    BEGIN
        UPDATE catalog.products SET name = 'FUNDA NEGRA' WHERE product_id = other_product_id;
        RAISE EXCEPTION 'Expected an inactive product name to remain reserved.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'products_normalized_name_key' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO catalog.products (name, warranty_days) VALUES ('Invalid warranty', -1);
        RAISE EXCEPTION 'Expected rejection of negative warranty days.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO catalog.products (name, minimum_stock) VALUES ('Invalid stock', -1);
        RAISE EXCEPTION 'Expected rejection of negative minimum stock.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO catalog.products (name, category_id) VALUES ('Invalid category', -1);
        RAISE EXCEPTION 'Expected rejection of an unknown category.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'products_category_id_fkey' THEN RAISE; END IF;
    END;
END;
$test$;
ROLLBACK;
