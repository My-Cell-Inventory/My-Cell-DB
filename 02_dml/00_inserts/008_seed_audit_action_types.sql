INSERT INTO audit.action_types (code, description, created_by) VALUES
    ('identity.user_created', 'User account created', 'system'),
    ('identity.user_updated', 'User account updated', 'system'),
    ('identity.user_deactivated', 'User account deactivated', 'system'),
    ('identity.user_reactivated', 'User account reactivated', 'system'),
    ('identity.module_granted', 'Module access granted', 'system'),
    ('identity.module_revoked', 'Module access revoked', 'system'),
    ('identity.age_notice_accepted', 'Age notice accepted during user registration', 'system');
