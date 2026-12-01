\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    fixture_store_id BIGINT;
    owner_id BIGINT;
    former_id BIGINT;
    replacement_id BIGINT;
    manager_role_id SMALLINT;
    former_session_id UUID;
    action_id SMALLINT;
    rejected_constraint TEXT;
BEGIN
    INSERT INTO stores.stores (name) VALUES ('HU-008 Store') RETURNING store_id INTO fixture_store_id;
    SELECT role_id INTO STRICT manager_role_id FROM identity.roles WHERE name = 'manager';
    SELECT action_type_id INTO STRICT action_id
    FROM audit.action_types WHERE code = 'identity.user_deactivated';

    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu008-o', 'Test', 'Owner', 'hu008-o@example.test', 'fixture-only')
    RETURNING user_id INTO owner_id;
    INSERT INTO identity.user_roles (user_id, role_id, is_principal)
    SELECT owner_id, role_id, TRUE FROM identity.roles WHERE name = 'owner';

    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash, store_id)
    VALUES ('test-hu008-f', 'Test', 'Former', 'hu008-f@example.test', 'fixture-only', fixture_store_id)
    RETURNING user_id INTO former_id;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash, store_id, is_active)
    VALUES ('test-hu008-r', 'Test', 'Replacement', 'hu008-r@example.test', 'fixture-only', fixture_store_id, FALSE)
    RETURNING user_id INTO replacement_id;
    INSERT INTO identity.user_roles (user_id, role_id)
    VALUES (former_id, manager_role_id), (replacement_id, manager_role_id);

    INSERT INTO identity.sessions (user_id, expires_at)
    VALUES (former_id, NOW() + INTERVAL '30 minutes') RETURNING session_id INTO former_session_id;

    PERFORM 1 FROM stores.stores WHERE store_id = fixture_store_id FOR UPDATE;

    -- Exercise the rollback path after writing the former user's closure and audit entry.
    BEGIN
        UPDATE identity.users SET is_active = FALSE WHERE user_id = former_id;
        UPDATE identity.sessions SET closed_at = NOW(), close_reason = 'manager_replaced'
        WHERE user_id = former_id AND closed_at IS NULL;
        INSERT INTO audit.audit_log (user_id, store_id, action_type_id, detail)
        VALUES (owner_id, fixture_store_id, action_id, 'Failed manager replacement');

        UPDATE identity.users SET is_active = TRUE, store_id = -1 WHERE user_id = replacement_id;
        RAISE EXCEPTION 'Expected the replacement assignment to fail.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'users_store_id_fkey' THEN RAISE; END IF;
    END;

    IF NOT EXISTS (SELECT 1 FROM stores.stores_with_current_manager
                   WHERE store_id = fixture_store_id AND manager_user_id = former_id)
       OR NOT EXISTS (SELECT 1 FROM identity.sessions
                      WHERE session_id = former_session_id AND closed_at IS NULL)
       OR NOT EXISTS (SELECT 1 FROM identity.users
                      WHERE user_id = replacement_id AND NOT is_active AND store_id = fixture_store_id)
       OR EXISTS (SELECT 1 FROM audit.audit_log
                  WHERE store_id = fixture_store_id AND detail = 'Failed manager replacement') THEN
        RAISE EXCEPTION 'The failed replacement must leave the original assignment, session and audit state.';
    END IF;

    UPDATE identity.users
    SET is_active = FALSE, updated_at = NOW(), updated_by = owner_id::text
    WHERE user_id = former_id;
    UPDATE identity.sessions
    SET closed_at = NOW(), close_reason = 'manager_replaced', updated_at = NOW(), updated_by = owner_id::text
    WHERE user_id = former_id AND closed_at IS NULL;
    UPDATE identity.users
    SET is_active = TRUE, updated_at = NOW(), updated_by = owner_id::text
    WHERE user_id = replacement_id;
    INSERT INTO audit.audit_log (user_id, store_id, action_type_id, detail, created_by)
    VALUES (owner_id, fixture_store_id, action_id, 'Replaced manager ' || former_id, owner_id::text);

    IF (SELECT count(*) FROM stores.stores_with_current_manager
        WHERE store_id = fixture_store_id AND manager_user_id = replacement_id) <> 1
       OR NOT EXISTS (SELECT 1 FROM identity.users
                      WHERE user_id = former_id AND NOT is_active AND store_id = fixture_store_id)
       OR identity.has_permission(former_id, 'catalog.view_sale_prices')
       OR NOT EXISTS (SELECT 1 FROM identity.sessions
                      WHERE session_id = former_session_id AND user_id = former_id
                        AND closed_at = NOW() AND close_reason = 'manager_replaced')
       OR NOT EXISTS (SELECT 1 FROM audit.audit_log
                      WHERE user_id = owner_id AND store_id = fixture_store_id AND action_type_id = action_id
                        AND detail = 'Replaced manager ' || former_id) THEN
        RAISE EXCEPTION 'Expected the new assignment, revoked access, preserved history and audit entry.';
    END IF;

    BEGIN
        UPDATE identity.users SET is_active = TRUE WHERE user_id = former_id;
        RAISE EXCEPTION 'Expected rejection when reactivating into an occupied store.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'users_one_active_manager_per_store' THEN RAISE; END IF;
    END;

    BEGIN
        UPDATE identity.users SET is_active = FALSE WHERE user_id = owner_id;
        RAISE EXCEPTION 'Expected rejection of principal deactivation.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    IF NOT EXISTS (SELECT 1 FROM identity.users WHERE user_id = owner_id AND is_active) THEN
        RAISE EXCEPTION 'Expected the principal to remain active.';
    END IF;

    UPDATE identity.users SET is_active = FALSE WHERE user_id = replacement_id;
    UPDATE identity.users SET is_active = TRUE WHERE user_id = former_id;
    IF NOT EXISTS (SELECT 1 FROM stores.stores_with_current_manager
                   WHERE store_id = fixture_store_id AND manager_user_id = former_id)
       OR NOT EXISTS (SELECT 1 FROM identity.sessions
                      WHERE session_id = former_session_id AND closed_at IS NOT NULL) THEN
        RAISE EXCEPTION 'Expected reactivation after freeing the slot without reopening the closed session.';
    END IF;
END;
$test$;

ROLLBACK;
