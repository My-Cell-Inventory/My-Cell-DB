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
