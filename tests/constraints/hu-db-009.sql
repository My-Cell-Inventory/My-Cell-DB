\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    store_a BIGINT;
    store_b BIGINT;
    seller_a BIGINT;
    seller_inactive BIGINT;
    rejected_constraint TEXT;
    active_sellers BIGINT[];
BEGIN
    INSERT INTO stores.stores (name) VALUES ('HU-009 Store A') RETURNING store_id INTO store_a;
    INSERT INTO stores.stores (name) VALUES ('HU-009 Store B') RETURNING store_id INTO store_b;

    INSERT INTO stores.sellers (name, store_id, created_by)
    VALUES ('Seller A', store_a, 'test-actor') RETURNING seller_id INTO seller_a;
    INSERT INTO stores.sellers (name, store_id)
    VALUES ('Inactive Seller A', store_a) RETURNING seller_id INTO seller_inactive;
    INSERT INTO stores.sellers (name, store_id)
    VALUES ('Seller B', store_b);

    UPDATE stores.sellers SET is_active = FALSE, updated_at = NOW(), updated_by = 'test-actor'
    WHERE seller_id = seller_inactive;
    UPDATE stores.sellers SET name = 'Edited Seller A', updated_at = NOW(), updated_by = 'test-actor'
    WHERE seller_id = seller_a;

    SELECT array_agg(seller_id ORDER BY name, seller_id) INTO active_sellers
    FROM stores.sellers
    WHERE store_id = store_a AND is_active AND deleted_at IS NULL;

    IF active_sellers IS DISTINCT FROM ARRAY[seller_a] OR NOT EXISTS (
        SELECT 1 FROM stores.sellers
        WHERE seller_id = seller_a AND name = 'Edited Seller A' AND updated_by = 'test-actor'
    ) THEN RAISE EXCEPTION 'Expected only the edited active seller from store A.'; END IF;

    IF NOT EXISTS (
        SELECT 1 FROM stores.sellers WHERE seller_id = seller_inactive AND store_id = store_a
          AND NOT is_active AND deleted_at IS NULL
    ) THEN RAISE EXCEPTION 'Expected deactivation to retain the seller and store reference.'; END IF;

    BEGIN
        INSERT INTO stores.sellers (name, store_id) VALUES ('Invalid Seller', -1);
        RAISE EXCEPTION 'Expected rejection of a nonexistent store.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'sellers_store_id_fkey' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO stores.sellers (name) VALUES ('Missing Store Seller');
        RAISE EXCEPTION 'Expected rejection of a missing store.';
    EXCEPTION WHEN not_null_violation THEN NULL;
    END;
END;
$test$;

ROLLBACK;
