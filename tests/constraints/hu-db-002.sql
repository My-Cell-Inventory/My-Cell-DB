\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    principal_id BIGINT;
    secondary_id BIGINT;
    manager_id BIGINT;
    fixture_store_id BIGINT;
    owner_role SMALLINT;
    manager_role SMALLINT;
    catalog_module SMALLINT;
BEGIN
    SELECT role_id INTO STRICT owner_role FROM identity.roles WHERE name = 'owner';
    SELECT role_id INTO STRICT manager_role FROM identity.roles WHERE name = 'manager';
    SELECT module_id INTO STRICT catalog_module FROM identity.modules WHERE code = 'RF-3';

    IF (SELECT count(*) FROM identity.modules WHERE code ~ '^RF-[1-9]$') <> 9 THEN
        RAISE EXCEPTION 'Expected all nine modules.';
    END IF;

    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu002-p', 'Test', 'Principal', 'hu002-p@example.test', 'fixture-only')
    RETURNING user_id INTO principal_id;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu002-s', 'Test', 'Secondary', 'hu002-s@example.test', 'fixture-only')
    RETURNING user_id INTO secondary_id;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu002-m', 'Test', 'Manager', 'hu002-m@example.test', 'fixture-only')
    RETURNING user_id INTO manager_id;
    INSERT INTO stores.stores (name) VALUES ('HU-002 Manager Store') RETURNING store_id INTO fixture_store_id;
    UPDATE identity.users SET store_id = fixture_store_id WHERE user_id = manager_id;

    INSERT INTO identity.user_roles (user_id, role_id, is_principal) VALUES
        (principal_id, owner_role, TRUE),
        (secondary_id, owner_role, FALSE),
        (manager_id, manager_role, FALSE);
    INSERT INTO identity.user_modules (user_id, module_id, granted_by, created_by)
    VALUES (secondary_id, catalog_module, principal_id, principal_id::text);

    IF NOT EXISTS (
        SELECT 1 FROM identity.user_roles AS ur
        JOIN identity.user_modules AS um USING (user_id)
        WHERE ur.user_id = secondary_id AND ur.role_id = owner_role
          AND um.module_id = catalog_module AND um.granted_by = principal_id
          AND um.created_at IS NOT NULL AND um.created_by = principal_id::text
    ) THEN
        RAISE EXCEPTION 'Expected owner role, RF-3 and grant attribution.';
    END IF;

    IF NOT identity.has_permission(secondary_id, 'catalog.manage')
        OR identity.has_permission(secondary_id, 'inventory.receive_stock')
        OR identity.has_permission(secondary_id, 'identity.delegate_modules')
        OR NOT identity.has_permission(principal_id, 'inventory.receive_stock')
        OR NOT identity.has_permission(manager_id, 'catalog.view_sale_prices')
        OR identity.has_permission(manager_id, 'catalog.manage') THEN
        RAISE EXCEPTION 'Unexpected effective permission.';
    END IF;

    BEGIN
        INSERT INTO identity.user_roles (user_id, role_id) VALUES (secondary_id, manager_role);
        RAISE EXCEPTION 'Expected rejection of a second role.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        UPDATE identity.user_roles SET is_principal = TRUE WHERE user_id = secondary_id;
        RAISE EXCEPTION 'Expected rejection of a second principal.';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        UPDATE identity.users SET is_active = FALSE WHERE user_id = principal_id;
        RAISE EXCEPTION 'Expected rejection of principal deactivation.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO identity.user_modules (user_id, module_id, granted_by)
        VALUES (secondary_id, catalog_module, secondary_id);
        RAISE EXCEPTION 'Expected rejection of unauthorized delegation.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    UPDATE identity.user_modules SET deleted_at = NOW(), deleted_by = principal_id::text
    WHERE user_id = secondary_id AND module_id = catalog_module;

    IF identity.has_permission(secondary_id, 'catalog.manage') THEN
        RAISE EXCEPTION 'A revoked grant must not authorize access.';
    END IF;
END;
$test$;

ROLLBACK;
