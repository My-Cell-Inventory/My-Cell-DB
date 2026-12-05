\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    owner_id BIGINT;
    manager_id BIGINT;
    local_id BIGINT;
    cash_id SMALLINT;
    closure_id BIGINT;
    alert_id BIGINT;
    expected NUMERIC;
    mismatch NUMERIC;
    constraint_hit TEXT;
BEGIN
    INSERT INTO stores.stores (name) VALUES ('HU-020 Store') RETURNING store_id INTO local_id;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu020-o', 'Test', 'Owner', 'hu020-o@example.test', 'fixture-only') RETURNING user_id INTO owner_id;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash, store_id)
    VALUES ('test-hu020-m', 'Test', 'Manager', 'hu020-m@example.test', 'fixture-only', local_id) RETURNING user_id INTO manager_id;
    INSERT INTO identity.user_roles (user_id, role_id)
    SELECT owner_id, role_id FROM identity.roles WHERE name = 'owner'
    UNION ALL SELECT manager_id, role_id FROM identity.roles WHERE name = 'manager';
    SELECT payment_method_id INTO STRICT cash_id FROM sales.payment_methods WHERE name = 'cash';

    INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, recorded_by_user_id, recorded_at)
    VALUES (local_id, 'income', 120, cash_id, manager_id, '2026-01-02 06:00:00+00'),
           (local_id, 'expense', 20, cash_id, manager_id, '2026-01-02 07:00:00+00');

    SELECT SUM(net_amount) INTO expected FROM sales.daily_cash_summary
    WHERE store_id = local_id AND business_date = DATE '2026-01-02';
    IF expected IS DISTINCT FROM 100 THEN RAISE EXCEPTION 'Expected balance of 100.'; END IF;

    INSERT INTO sales.cash_closures (store_id, closure_date, expected_amount, counted_amount, closed_by_user_id)
    VALUES (local_id, DATE '2026-01-02', expected, 90, manager_id)
    RETURNING cash_closure_id INTO closure_id;
    SELECT c.difference INTO STRICT mismatch FROM sales.cash_closure_history AS c
    WHERE c.cash_closure_id = closure_id;
    IF mismatch IS DISTINCT FROM -10 THEN RAISE EXCEPTION 'Expected cash discrepancy of -10.'; END IF;

    INSERT INTO audit.notifications (notification_type_id, store_id, message)
    SELECT notification_type_id, local_id, 'Cash discrepancy for closure ' || closure_id
    FROM audit.notification_types WHERE code = 'cash_discrepancy' AND mismatch <> 0
    RETURNING notification_id INTO alert_id;
    INSERT INTO audit.notification_recipients (notification_id, user_id)
    VALUES (alert_id, owner_id), (alert_id, manager_id);
    IF (SELECT count(*) FROM audit.notification_recipients WHERE notification_id = alert_id AND read_at IS NULL) <> 2
    THEN RAISE EXCEPTION 'Expected an unread alert for each recipient.'; END IF;

    BEGIN
        INSERT INTO sales.cash_closures (store_id, closure_date, expected_amount, counted_amount, closed_by_user_id)
        VALUES (local_id, DATE '2026-01-02', 100, 100, manager_id);
        RAISE EXCEPTION 'Expected duplicate closure rejection.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS constraint_hit = CONSTRAINT_NAME;
        IF constraint_hit <> 'cash_closures_store_date_key' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, recorded_by_user_id)
        VALUES (local_id, 'expense', 10, -1, manager_id);
        RAISE EXCEPTION 'Expected unknown payment method rejection.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS constraint_hit = CONSTRAINT_NAME;
        IF constraint_hit <> 'cash_movements_payment_method_id_fkey' THEN RAISE; END IF;
    END;
END;
$test$;
ROLLBACK;
