ALTER TABLE identity.users DROP COLUMN manager_store_id RESTRICT;

ALTER TABLE identity.verification_codes DROP CONSTRAINT verification_codes_user_id_fkey;

ALTER TABLE identity.notice_acceptances
    DROP CONSTRAINT notice_acceptances_registered_by_user_id_fkey,
    DROP CONSTRAINT notice_acceptances_registered_user_id_fkey;

ALTER TABLE identity.user_modules DROP CONSTRAINT user_modules_granted_by_fkey;
ALTER TABLE identity.user_modules DROP CONSTRAINT user_modules_module_id_fkey;
ALTER TABLE identity.user_modules DROP CONSTRAINT user_modules_user_id_fkey;
ALTER TABLE identity.user_roles DROP CONSTRAINT user_roles_role_id_fkey;
ALTER TABLE identity.user_roles DROP CONSTRAINT user_roles_user_id_fkey;
ALTER TABLE identity.role_permissions DROP CONSTRAINT role_permissions_permission_id_fkey;
ALTER TABLE identity.role_permissions DROP CONSTRAINT role_permissions_role_id_fkey;
ALTER TABLE identity.permissions DROP CONSTRAINT permissions_module_id_fkey;
ALTER TABLE identity.sessions DROP CONSTRAINT sessions_user_id_fkey;
ALTER TABLE identity.users DROP CONSTRAINT users_created_by_user_id_fkey;
