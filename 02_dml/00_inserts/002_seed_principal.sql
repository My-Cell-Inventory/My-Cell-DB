WITH principal_user AS (
    INSERT INTO identity.users (
        document_number,
        first_names,
        last_names,
        email,
        password_hash,
        created_by
    )
    VALUES (
        '1076505530',
        'Dueño',
        'Principal',
        'mjrodriguez0620@gmail.com',
        '$2b$12$OBeM7Y/tiky/70N5vBa1keax5YAAnJEkeQoeRpXrJle58Q91zCjhW',
        'seed'
    )
    ON CONFLICT (document_number) DO UPDATE
    SET
        first_names = EXCLUDED.first_names,
        last_names = EXCLUDED.last_names,
        email = EXCLUDED.email,
        password_hash = EXCLUDED.password_hash,
        is_active = TRUE,
        deleted_at = NULL,
        updated_by = 'seed'
    RETURNING user_id
)
INSERT INTO identity.user_roles (
    user_id,
    role_id,
    is_principal,
    created_by
)
SELECT
    principal_user.user_id,
    identity.roles.role_id,
    TRUE,
    'seed'
FROM principal_user
CROSS JOIN identity.roles
WHERE identity.roles.name = 'owner'
ON CONFLICT (user_id) DO UPDATE
SET
    role_id = EXCLUDED.role_id,
    is_principal = TRUE,
    deleted_at = NULL,
    updated_by = 'seed';
