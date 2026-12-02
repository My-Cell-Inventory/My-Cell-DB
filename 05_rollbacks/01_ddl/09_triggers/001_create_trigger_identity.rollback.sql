DROP TRIGGER guard_module_grant ON identity.user_modules;
DROP TRIGGER guard_principal_account ON identity.users;
DROP TRIGGER guard_principal_role ON identity.user_roles;
DROP FUNCTION identity.guard_module_grant() RESTRICT;
DROP FUNCTION identity.guard_principal_account() RESTRICT;
DROP FUNCTION identity.guard_principal_role() RESTRICT;
