\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    registrar_id BIGINT;
    secondary_id BIGINT;
    owner_role_id SMALLINT;
    catalog_module_id SMALLINT;
    violated_constraint TEXT;
BEGIN
    SELECT role_id INTO STRICT owner_role_id FROM identity.roles WHERE name = 'owner';
    SELECT module_id INTO STRICT catalog_module_id FROM identity.modules WHERE code = 'RF-3';
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu004-p', 'Test', 'Registrar', 'hu004-p@example.test', 'fixture-only')
    RETURNING user_id INTO registrar_id;
    INSERT INTO identity.user_roles (user_id, role_id, is_principal)
    VALUES (registrar_id, owner_role_id, TRUE);

    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu004-s', 'Test', 'Secondary', 'hu004-s@example.test', 'fixture-only')
    RETURNING user_id INTO secondary_id;
    INSERT INTO identity.user_roles (user_id, role_id)
    VALUES (secondary_id, owner_role_id);
    INSERT INTO identity.user_modules (user_id, module_id, granted_by)
    VALUES (secondary_id, catalog_module_id, registrar_id);
    INSERT INTO identity.notice_acceptances
        (registered_user_id, registered_by_user_id, notice_version, accepted_at, created_by)
    VALUES (secondary_id, registrar_id, 'test-v1', NOW(), registrar_id::text);

    INSERT INTO audit.audit_log (user_id, action_type_id, detail)
    SELECT registrar_id, action_type_id, 'Age notice accepted for account ' || secondary_id
    FROM audit.action_types WHERE code = 'identity.age_notice_accepted';

    IF NOT EXISTS (
        SELECT 1 FROM identity.notice_acceptances AS a
        JOIN identity.users AS u ON u.user_id = a.registered_user_id
        JOIN audit.audit_log AS log ON log.user_id = a.registered_by_user_id
        JOIN audit.action_types AS action USING (action_type_id)
        WHERE u.user_id = secondary_id AND a.registered_by_user_id = registrar_id
          AND a.notice_version = 'test-v1' AND a.accepted_at = NOW()
          AND log.detail = 'Age notice accepted for account ' || secondary_id
          AND action.code = 'identity.age_notice_accepted'
    ) OR NOT identity.has_permission(secondary_id, 'catalog.manage') THEN
        RAISE EXCEPTION 'Expected acceptance evidence, audit entry and delegated module.';
    END IF;

    BEGIN
        INSERT INTO identity.notice_acceptances
            (registered_user_id, registered_by_user_id, notice_version, accepted_at)
        VALUES (secondary_id, -1, 'test-v1', NOW());
        RAISE EXCEPTION 'Expected invalid registrar rejection.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'notice_acceptances_registered_by_user_id_fkey' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO identity.notice_acceptances
            (registered_user_id, registered_by_user_id, notice_version, accepted_at)
        VALUES (-1, registrar_id, 'test-v1', NOW());
        RAISE EXCEPTION 'Expected invalid registered user rejection.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'notice_acceptances_registered_user_id_fkey' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
        VALUES ('test-hu004-no-notice', 'Test', 'Rejected', 'hu004-r@example.test', 'fixture-only');
        INSERT INTO identity.notice_acceptances (registered_user_id, registered_by_user_id, notice_version)
        SELECT user_id, registrar_id, 'test-v1'
        FROM identity.users WHERE document_number = 'test-hu004-no-notice';
        RAISE EXCEPTION 'Expected rejection of a missing acceptance timestamp.';
    EXCEPTION WHEN not_null_violation THEN NULL;
    END;

    IF EXISTS (SELECT 1 FROM identity.users WHERE document_number = 'test-hu004-no-notice') THEN
        RAISE EXCEPTION 'The failed acceptance must roll back the account insert.';
    END IF;
END;
$test$;

ROLLBACK;
