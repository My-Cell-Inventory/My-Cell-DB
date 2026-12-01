CREATE VIEW stores.stores_with_current_manager AS
SELECT s.store_id, s.name, s.address, s.semiannual_count_start_date, s.is_active, s.created_at,
       manager.user_id AS manager_user_id
FROM stores.stores AS s
LEFT JOIN (
    SELECT u.store_id, u.user_id
    FROM identity.users AS u
    JOIN identity.user_roles AS ur USING (user_id)
    JOIN identity.roles AS r USING (role_id)
    WHERE r.name = 'manager'
      AND u.is_active AND u.deleted_at IS NULL
      AND ur.deleted_at IS NULL AND r.deleted_at IS NULL
) AS manager ON manager.store_id = s.store_id AND s.is_active
WHERE s.deleted_at IS NULL;
