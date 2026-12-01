ALTER TABLE audit.audit_log
    DROP CONSTRAINT audit_log_action_type_id_fkey,
    DROP CONSTRAINT audit_log_user_id_fkey;
