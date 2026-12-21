INSERT INTO audit.action_types (code, description, created_by)
VALUES ('identity.access_denied', 'Access denied', 'system')
ON CONFLICT (code) DO UPDATE
SET
    description = EXCLUDED.description,
    updated_by = 'system',
    updated_at = NOW();
