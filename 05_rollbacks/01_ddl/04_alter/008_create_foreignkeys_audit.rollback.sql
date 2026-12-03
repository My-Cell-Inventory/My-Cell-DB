ALTER TABLE audit.notification_recipients -- destinatario de notificación
    DROP CONSTRAINT notification_recipients_user_id_fkey,
    DROP CONSTRAINT notification_recipients_notification_id_fkey;

ALTER TABLE audit.notifications -- notificación
    DROP CONSTRAINT notifications_store_id_fkey,
    DROP CONSTRAINT notifications_type_id_fkey;

ALTER TABLE audit.smtp_configuration DROP CONSTRAINT smtp_configuration_updated_by_user_id_fkey;

ALTER TABLE audit.audit_log
    DROP CONSTRAINT audit_log_action_type_id_fkey,
    DROP CONSTRAINT audit_log_user_id_fkey;
