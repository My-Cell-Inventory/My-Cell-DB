\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    assigned_store_id BIGINT;
    empty_store_id BIGINT;
    manager_id BIGINT;
    log_id BIGINT;
    violated_constraint TEXT;
BEGIN
    INSERT INTO stores.stores (name, address, semiannual_count_start_date)
    VALUES ('HU-006 Center', 'Example address', DATE '2026-01-01')
    RETURNING store_id INTO assigned_store_id;
    INSERT INTO stores.stores (name) VALUES ('HU-006 North') RETURNING store_id INTO empty_store_id;

    IF (SELECT COUNT(*) FROM stores.stores_with_current_manager
        WHERE store_id IN (assigned_store_id, empty_store_id) AND manager_user_id IS NULL) <> 2 THEN
        RAISE EXCEPTION 'Expected both stores without an assigned manager.';
    END IF;

    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash, store_id)
    VALUES ('test-hu006-m', 'Test', 'Manager', 'hu006@example.test', 'fixture-only', assigned_store_id)
    RETURNING user_id INTO manager_id;
    INSERT INTO identity.user_roles (user_id, role_id)
    SELECT manager_id, role_id FROM identity.roles WHERE name = 'manager';

    IF NOT EXISTS (SELECT 1 FROM stores.stores_with_current_manager
                   WHERE store_id = assigned_store_id AND manager_user_id = manager_id)
       OR NOT EXISTS (SELECT 1 FROM stores.stores_with_current_manager
                      WHERE store_id = empty_store_id AND manager_user_id IS NULL) THEN
        RAISE EXCEPTION 'Expected the active manager only for the assigned store.';
    END IF;

    INSERT INTO audit.audit_log (user_id, store_id, action_type_id, detail)
    SELECT manager_id, assigned_store_id, action_type_id, 'Historical store fixture'
    FROM audit.action_types WHERE code = 'identity.user_updated'
    RETURNING audit_log_id INTO log_id;

    BEGIN
        INSERT INTO stores.stores (name) VALUES ('HU-006 Center');
        RAISE EXCEPTION 'Expected rejection of a duplicate name.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        UPDATE identity.users SET store_id = -1 WHERE user_id = manager_id;
        RAISE EXCEPTION 'Expected rejection of a nonexistent store.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'users_store_id_fkey' THEN RAISE; END IF;
    END;

    BEGIN
        UPDATE audit.audit_log SET store_id = -1 WHERE audit_log_id = log_id;
        RAISE EXCEPTION 'Expected rejection of a nonexistent audit store.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'audit_log_store_id_fkey' THEN RAISE; END IF;
    END;

    UPDATE stores.stores SET name = 'HU-006 Center Updated', is_active = FALSE WHERE store_id = assigned_store_id;

    IF NOT EXISTS (SELECT 1 FROM stores.stores_with_current_manager WHERE store_id = assigned_store_id
                   AND name = 'HU-006 Center Updated' AND NOT is_active AND manager_user_id IS NULL)
       OR NOT EXISTS (SELECT 1 FROM identity.users WHERE user_id = manager_id AND store_id = assigned_store_id)
       OR NOT EXISTS (SELECT 1 FROM audit.audit_log WHERE audit_log_id = log_id AND store_id = assigned_store_id) THEN
        RAISE EXCEPTION 'Expected deactivation to preserve historical references.';
    END IF;
END;
$test$;

ROLLBACK;
