CREATE INDEX notification_recipients_unread_user_idx
    ON audit.notification_recipients (user_id, notification_id)
    WHERE read_at IS NULL AND deleted_at IS NULL;
