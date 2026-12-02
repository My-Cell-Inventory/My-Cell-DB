DELETE FROM audit.action_types WHERE code IN (
    'identity.user_created',
    'identity.user_updated',
    'identity.user_deactivated',
    'identity.user_reactivated',
    'identity.module_granted',
    'identity.module_revoked',
    'identity.age_notice_accepted'
);
