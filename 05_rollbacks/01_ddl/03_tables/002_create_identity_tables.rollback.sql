DROP TRIGGER guard_principal_account ON identity.users;
DROP FUNCTION identity.guard_principal_account();
DROP FUNCTION identity.has_permission(BIGINT, VARCHAR);
DROP TABLE identity.user_modules RESTRICT;
DROP FUNCTION identity.guard_module_grant();
DROP TABLE identity.user_roles RESTRICT;
DROP FUNCTION identity.guard_principal_role();
DROP TABLE identity.role_permissions RESTRICT;
DROP TABLE identity.permissions RESTRICT;
DROP TABLE identity.roles RESTRICT;
DROP TABLE identity.modules RESTRICT;

ALTER TABLE identity.sessions
    DROP COLUMN deleted_at, DROP COLUMN deleted_by, DROP COLUMN updated_by,
    DROP COLUMN updated_at, DROP COLUMN created_by;
ALTER TABLE identity.users
    DROP COLUMN deleted_at, DROP COLUMN deleted_by, DROP COLUMN updated_by,
    DROP COLUMN updated_at, DROP COLUMN created_by;
ALTER TABLE identity.users RENAME COLUMN created_by_user_id TO created_by;
