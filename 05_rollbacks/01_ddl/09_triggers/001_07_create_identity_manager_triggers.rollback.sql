DROP TRIGGER guard_manager_role_catalog ON identity.roles;
DROP TRIGGER refresh_manager_store_slot ON identity.user_roles;
DROP TRIGGER sync_manager_store_slot ON identity.users;
DROP FUNCTION identity.guard_manager_role_catalog() RESTRICT;
DROP FUNCTION identity.refresh_manager_store_slot() RESTRICT;
DROP FUNCTION identity.sync_manager_store_slot() RESTRICT;
