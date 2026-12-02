ALTER TABLE identity.users ADD CONSTRAINT users_created_by_user_id_fkey FOREIGN KEY (created_by_user_id) REFERENCES identity.users (user_id); -- usuario
ALTER TABLE identity.sessions ADD CONSTRAINT sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES identity.users (user_id); -- sesión
ALTER TABLE identity.permissions ADD CONSTRAINT permissions_module_id_fkey FOREIGN KEY (module_id) REFERENCES identity.modules (module_id); -- permiso
ALTER TABLE identity.role_permissions ADD CONSTRAINT role_permissions_role_id_fkey FOREIGN KEY (role_id) REFERENCES identity.roles (role_id); -- permisos del rol
ALTER TABLE identity.role_permissions ADD CONSTRAINT role_permissions_permission_id_fkey FOREIGN KEY (permission_id) REFERENCES identity.permissions (permission_id); -- permisos del rol
ALTER TABLE identity.user_roles ADD CONSTRAINT user_roles_user_id_fkey FOREIGN KEY (user_id) REFERENCES identity.users (user_id); -- rol del usuario
ALTER TABLE identity.user_roles ADD CONSTRAINT user_roles_role_id_fkey FOREIGN KEY (role_id) REFERENCES identity.roles (role_id); -- rol del usuario
ALTER TABLE identity.user_modules ADD CONSTRAINT user_modules_user_id_fkey FOREIGN KEY (user_id) REFERENCES identity.users (user_id); -- módulos del usuario
ALTER TABLE identity.user_modules ADD CONSTRAINT user_modules_module_id_fkey FOREIGN KEY (module_id) REFERENCES identity.modules (module_id); -- módulos del usuario
ALTER TABLE identity.user_modules ADD CONSTRAINT user_modules_granted_by_fkey FOREIGN KEY (granted_by) REFERENCES identity.users (user_id); -- módulos del usuario

ALTER TABLE identity.notice_acceptances -- aceptación del aviso
    ADD CONSTRAINT notice_acceptances_registered_user_id_fkey
        FOREIGN KEY (registered_user_id) REFERENCES identity.users (user_id),
    ADD CONSTRAINT notice_acceptances_registered_by_user_id_fkey
        FOREIGN KEY (registered_by_user_id) REFERENCES identity.users (user_id);

ALTER TABLE identity.verification_codes -- código de verificación
    ADD CONSTRAINT verification_codes_user_id_fkey FOREIGN KEY (user_id)
        REFERENCES identity.users (user_id);

ALTER TABLE identity.users ADD COLUMN manager_store_id BIGINT; -- usuario

UPDATE identity.users AS u
SET manager_store_id = u.store_id
FROM identity.user_roles AS ur JOIN identity.roles AS r USING (role_id)
WHERE ur.user_id = u.user_id AND r.name = 'manager'
  AND u.is_active AND u.deleted_at IS NULL
  AND ur.deleted_at IS NULL AND r.deleted_at IS NULL;

DO $migration$
BEGIN
    IF EXISTS (
        SELECT 1 FROM identity.users AS u
        JOIN identity.user_roles AS ur USING (user_id)
        JOIN identity.roles AS r USING (role_id)
        WHERE r.name = 'manager' AND u.is_active AND u.deleted_at IS NULL
          AND ur.deleted_at IS NULL AND r.deleted_at IS NULL AND u.store_id IS NULL
    ) THEN
        RAISE EXCEPTION 'Assign a store to each active manager before applying HU-DB-007.';
    END IF;
END;
$migration$;
