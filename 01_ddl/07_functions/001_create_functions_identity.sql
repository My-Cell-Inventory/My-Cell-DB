CREATE FUNCTION identity.has_permission(account_id BIGINT, permission_code VARCHAR)
RETURNS BOOLEAN LANGUAGE sql STABLE AS $function$
    SELECT EXISTS (
        SELECT 1
        FROM identity.users AS u
        JOIN identity.user_roles AS ur USING (user_id)
        JOIN identity.roles AS r USING (role_id)
        JOIN identity.role_permissions AS rp USING (role_id)
        JOIN identity.permissions AS p USING (permission_id)
        JOIN identity.modules AS m USING (module_id)
        WHERE u.user_id = account_id AND p.code = permission_code
          AND u.is_active AND u.deleted_at IS NULL AND ur.deleted_at IS NULL
          AND r.deleted_at IS NULL AND rp.deleted_at IS NULL
          AND p.deleted_at IS NULL AND m.deleted_at IS NULL
          AND (
              ur.is_principal
              OR (r.name = 'manager' AND p.code <> 'identity.delegate_modules')
              OR (r.name = 'owner' AND p.code <> 'identity.delegate_modules' AND EXISTS (
                  SELECT 1 FROM identity.user_modules AS um
                  WHERE um.user_id = u.user_id AND um.module_id = m.module_id AND um.deleted_at IS NULL
              ))
          )
    );
$function$;
