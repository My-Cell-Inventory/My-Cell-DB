\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    local_id BIGINT;
    owner_id BIGINT;
    manager_id BIGINT;
    another_id BIGINT;
    manager_role_id SMALLINT;
    rejected_constraint TEXT;
BEGIN
    INSERT INTO stores.stores (name) VALUES ('HU-007 Store') RETURNING store_id INTO local_id;
    SELECT role_id INTO STRICT manager_role_id FROM identity.roles WHERE name = 'manager';
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu007-o', 'Test', 'Owner', 'hu007-o@example.test', 'fixture-only')
    RETURNING user_id INTO owner_id;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash, store_id)
    VALUES ('test-hu007-m', 'Test', 'Manager', 'hu007-m@example.test', 'fixture-only', local_id)
    RETURNING user_id INTO manager_id;
    INSERT INTO identity.user_roles (user_id, role_id) VALUES (manager_id, manager_role_id);
    INSERT INTO identity.notice_acceptances (registered_user_id, registered_by_user_id, notice_version, accepted_at)
    VALUES (manager_id, owner_id, 'test-v1', NOW());

    IF NOT EXISTS (
        SELECT 1 FROM stores.stores_with_current_manager AS s
        JOIN identity.notice_acceptances AS a ON a.registered_user_id = s.manager_user_id
        WHERE s.store_id = local_id AND s.manager_user_id = manager_id
          AND a.registered_by_user_id = owner_id AND a.notice_version = 'test-v1'
    ) THEN RAISE EXCEPTION 'Expected the assigned manager and notice acceptance.'; END IF;

    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu007-c', 'Test', 'Candidate', 'hu007-c@example.test', 'fixture-only')
    RETURNING user_id INTO another_id;

    BEGIN
        INSERT INTO identity.user_roles (user_id, role_id) VALUES (another_id, manager_role_id);
        RAISE EXCEPTION 'Expected rejection of an active manager without a store.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        UPDATE identity.users SET store_id = -1 WHERE user_id = another_id;
        RAISE EXCEPTION 'Expected rejection of a nonexistent store.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'users_store_id_fkey' THEN RAISE; END IF;
    END;

    UPDATE identity.users SET store_id = local_id WHERE user_id = another_id;
    BEGIN
        INSERT INTO identity.user_roles (user_id, role_id) VALUES (another_id, manager_role_id);
        RAISE EXCEPTION 'Expected rejection of a second active manager.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'users_one_active_manager_per_store' THEN RAISE; END IF;
    END;

    UPDATE identity.users SET is_active = FALSE WHERE user_id = manager_id;
    INSERT INTO identity.user_roles (user_id, role_id) VALUES (another_id, manager_role_id);
    IF NOT EXISTS (
        SELECT 1 FROM stores.stores_with_current_manager
        WHERE store_id = local_id AND manager_user_id = another_id
    ) THEN RAISE EXCEPTION 'Expected the slot to be released after deactivation.'; END IF;
END;
$test$;

ROLLBACK;
