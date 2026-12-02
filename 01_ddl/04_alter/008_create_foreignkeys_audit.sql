ALTER TABLE audit.audit_log -- bitácora
    ADD CONSTRAINT audit_log_user_id_fkey FOREIGN KEY (user_id) REFERENCES identity.users (user_id),
    ADD CONSTRAINT audit_log_action_type_id_fkey FOREIGN KEY (action_type_id)
        REFERENCES audit.action_types (action_type_id);

-- Add the store_id foreign key when HU-DB-006 creates the stores table.

ALTER TABLE audit.smtp_configuration -- configuración SMTP
    ADD CONSTRAINT smtp_configuration_updated_by_user_id_fkey FOREIGN KEY (updated_by_user_id)
        REFERENCES identity.users (user_id);
