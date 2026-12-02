ALTER TABLE audit.smtp_configuration DROP CONSTRAINT smtp_configuration_updated_by_user_id_fkey;

ALTER TABLE audit.audit_log
    DROP CONSTRAINT audit_log_action_type_id_fkey,
    DROP CONSTRAINT audit_log_user_id_fkey;
