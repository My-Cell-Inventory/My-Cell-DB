\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    owner_id BIGINT;
    inactive_id BIGINT;
    shop BIGINT;
    other_shop BIGINT;
    fixture_action_id SMALLINT;
    other_action SMALLINT;
    alert_type SMALLINT;
    sent_id BIGINT;
    failed_id BIGINT;
    start_at TIMESTAMPTZ := '2026-01-02 05:00:00+00';
    end_at TIMESTAMPTZ := '2026-01-03 05:00:00+00';
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu031-o', 'Test', 'Owner', 'hu031-o@example.test', 'fixture-only') RETURNING user_id INTO owner_id;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash, is_active)
    VALUES ('test-hu031-a', 'Test', 'Inactive', 'hu031-a@example.test', 'fixture-only', FALSE) RETURNING user_id INTO inactive_id;
    INSERT INTO stores.stores (name) VALUES ('HU-031 Store') RETURNING store_id INTO shop;
    INSERT INTO stores.stores (name) VALUES ('HU-031 Other Store') RETURNING store_id INTO other_shop;
    SELECT action_type_id INTO STRICT fixture_action_id FROM audit.action_types WHERE code = 'identity.user_updated';
    SELECT action_type_id INTO STRICT other_action FROM audit.action_types WHERE code = 'identity.user_created';

    INSERT INTO audit.audit_log (user_id, store_id, action_type_id, detail, recorded_at)
    VALUES (inactive_id, shop, fixture_action_id, 'In scope', start_at),
           (inactive_id, shop, fixture_action_id, 'End boundary', end_at),
           (inactive_id, NULL, fixture_action_id, 'Global', start_at),
           (inactive_id, other_shop, fixture_action_id, 'Other store', start_at),
           (owner_id, shop, fixture_action_id, 'Other user', start_at),
           (inactive_id, shop, other_action, 'Other action', start_at);

    IF (SELECT array_agg(detail) FROM audit.audit_log_history
        WHERE user_id = inactive_id AND store_id = shop AND action_type_id = fixture_action_id
          AND recorded_at >= start_at AND recorded_at < end_at
          AND first_names = 'Test' AND last_names = 'Inactive' AND NOT actor_is_active)
        IS DISTINCT FROM ARRAY['In scope']::text[]
    THEN RAISE EXCEPTION 'Unexpected audit results.'; END IF;
    IF NOT EXISTS (SELECT FROM audit.audit_log_history WHERE user_id = inactive_id AND store_id IS NULL AND detail = 'Global')
    THEN RAISE EXCEPTION 'Expected global entry in unscoped history.'; END IF;

    SELECT notification_type_id INTO STRICT alert_type FROM audit.notification_types WHERE code = 'damaged_product';
    INSERT INTO audit.notifications (notification_type_id, store_id, message)
    VALUES (alert_type, shop, 'Confirmed email fixture') RETURNING notification_id INTO sent_id;
    INSERT INTO audit.notifications (notification_type_id, store_id, message)
    VALUES (alert_type, shop, 'Failed email fixture') RETURNING notification_id INTO failed_id;
    INSERT INTO audit.notification_recipients (notification_id, user_id)
    VALUES (sent_id, owner_id), (failed_id, owner_id);

    -- Simulate the database update after confirmation from the transport.
    UPDATE audit.notifications SET email_sent_at = NOW() WHERE notification_id = sent_id;
    IF NOT EXISTS (
        SELECT FROM audit.notifications AS n JOIN audit.notification_recipients AS r USING (notification_id)
        WHERE n.notification_id = sent_id AND r.user_id = owner_id AND n.email_sent_at = NOW() AND r.read_at IS NULL
    ) OR NOT EXISTS (
        SELECT FROM audit.notifications AS n JOIN audit.notification_recipients AS r USING (notification_id)
        WHERE n.notification_id = failed_id AND r.user_id = owner_id AND n.email_sent_at IS NULL AND r.read_at IS NULL
    )
    THEN RAISE EXCEPTION 'Expected the panel to retain both notifications.'; END IF;
END;
$test$;
ROLLBACK;
