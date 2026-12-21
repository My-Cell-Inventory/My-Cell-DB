INSERT INTO stores.stores (
    name,
    address,
    is_active,
    created_by
)
VALUES (
    'Local Principal',
    'Dirección por configurar',
    TRUE,
    'seed'
)
ON CONFLICT (name) DO UPDATE
SET
    address = EXCLUDED.address,
    is_active = TRUE,
    deleted_at = NULL,
    updated_by = 'seed',
    updated_at = NOW();
