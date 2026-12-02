\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    actor_id BIGINT;
    action_id SMALLINT;
    entry_id BIGINT;
    fixture_store_id BIGINT;
    violated_constraint TEXT;
BEGIN
    SELECT action_type_id INTO STRICT action_id
    FROM audit.action_types WHERE code = 'identity.user_updated';

    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu003', 'Test', 'Owner', 'hu003@example.test', 'fixture-only')
    RETURNING user_id INTO actor_id;

    UPDATE identity.users SET first_names = 'Updated' WHERE user_id = actor_id;
    INSERT INTO audit.audit_log (user_id, action_type_id, detail, created_by)
    VALUES (actor_id, action_id, 'Updated first name', actor_id::text)
    RETURNING audit_log_id INTO entry_id;

    IF NOT EXISTS (
        SELECT 1 FROM audit.audit_log AS log JOIN audit.action_types AS action USING (action_type_id)
        WHERE log.audit_log_id = entry_id AND log.user_id = actor_id
          AND action.code = 'identity.user_updated' AND log.detail = 'Updated first name'
          AND log.recorded_at = CURRENT_TIMESTAMP AND log.created_at = CURRENT_TIMESTAMP
          AND log.store_id IS NULL AND log.created_by = actor_id::text
    ) THEN
        RAISE EXCEPTION 'Expected audit entry with actor, action, timestamp and detail.';
    END IF;

    INSERT INTO stores.stores (name) VALUES ('HU-003 Store Fixture') RETURNING store_id INTO fixture_store_id;
    INSERT INTO audit.audit_log (user_id, store_id, action_type_id, detail)
    VALUES (actor_id, fixture_store_id, action_id, 'Store context fixture');
    IF NOT EXISTS (
        SELECT 1 FROM audit.audit_log WHERE user_id = actor_id AND store_id = fixture_store_id
          AND detail = 'Store context fixture'
    ) THEN
        RAISE EXCEPTION 'Expected optional store context.';
    END IF;

    BEGIN
        INSERT INTO audit.audit_log (user_id, action_type_id, detail)
        VALUES (actor_id, -1, 'Unknown action');
        RAISE EXCEPTION 'Expected rejection of an unknown action.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'audit_log_action_type_id_fkey' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO audit.audit_log (user_id, action_type_id, detail)
        VALUES (-1, action_id, 'Unknown actor');
        RAISE EXCEPTION 'Expected rejection of an unknown actor.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'audit_log_user_id_fkey' THEN RAISE; END IF;
    END;

    BEGIN
        UPDATE identity.users SET first_names = 'Failed' WHERE user_id = actor_id;
        INSERT INTO audit.audit_log (user_id, action_type_id, detail)
        VALUES (actor_id, action_id, 'Failed operation');
        RAISE EXCEPTION 'Simulated failure' USING ERRCODE = 'P0002';
    EXCEPTION WHEN no_data_found THEN NULL;
    END;

    IF EXISTS (SELECT 1 FROM audit.audit_log WHERE user_id = actor_id AND detail = 'Failed operation')
       OR NOT EXISTS (SELECT 1 FROM identity.users WHERE user_id = actor_id AND first_names = 'Updated') THEN
        RAISE EXCEPTION 'The failed change and its audit entry must roll back together.';
    END IF;
END;
$test$;

ROLLBACK;
