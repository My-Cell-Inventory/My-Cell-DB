\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    user_a BIGINT;
    user_b BIGINT;
    alert_id BIGINT;
    violation TEXT;
BEGIN
    IF (SELECT count(*) FROM audit.notification_types WHERE code IN (
        'sale_below_cost','cash_discrepancy','exchange_approved','warranty_registered',
        'damaged_product','low_stock','physical_inventory_due'
    )) <> 7 THEN RAISE EXCEPTION 'Expected seven seeded notification types.'; END IF;

    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu016-a', 'Test', 'First', 'hu016-a@example.test', 'fixture-only') RETURNING user_id INTO user_a;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu016-b', 'Test', 'Second', 'hu016-b@example.test', 'fixture-only') RETURNING user_id INTO user_b;
    INSERT INTO audit.notifications (notification_type_id, message)
    SELECT notification_type_id, 'Test notification' FROM audit.notification_types WHERE code = 'cash_discrepancy'
    RETURNING notification_id INTO alert_id;
    INSERT INTO audit.notification_recipients (notification_id, user_id)
    VALUES (alert_id, user_a), (alert_id, user_b);

    UPDATE audit.notification_recipients SET read_at = NOW()
    WHERE notification_id = alert_id AND user_id = user_a AND read_at IS NULL;

    IF NOT EXISTS (SELECT FROM audit.notification_recipients WHERE notification_id = alert_id AND user_id = user_a AND read_at IS NOT NULL)
       OR NOT EXISTS (SELECT FROM audit.notification_recipients WHERE notification_id = alert_id AND user_id = user_b AND read_at IS NULL)
    THEN RAISE EXCEPTION 'Reading the alert must affect only the selected recipient.'; END IF;

    BEGIN
        INSERT INTO audit.notification_recipients (notification_id, user_id) VALUES (alert_id, user_a);
        RAISE EXCEPTION 'Expected duplicate recipient rejection.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS violation = CONSTRAINT_NAME;
        IF violation <> 'notification_recipients_pkey' THEN RAISE; END IF;
    END;
END;
$test$;
ROLLBACK;
