\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    owner_id BIGINT;
    shop BIGINT;
    unplanned_shop BIGINT;
    product BIGINT;
    count_id BIGINT;
    alert_type SMALLINT;
    alert BIGINT;
    affected INTEGER;
    rejected_constraint TEXT;
    due DATE;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu030', 'Test', 'Owner', 'hu030@example.test', 'fixture-only') RETURNING user_id INTO owner_id;
    INSERT INTO stores.stores (name, semiannual_count_start_date)
    VALUES ('HU-030 Store', DATE '2026-08-31') RETURNING store_id INTO shop;
    INSERT INTO stores.stores (name) VALUES ('HU-030 Unplanned Store') RETURNING store_id INTO unplanned_shop;
    INSERT INTO catalog.products (name) VALUES ('HU-030 Product') RETURNING product_id INTO product;
    INSERT INTO stock_control.physical_inventories (store_id, count_date, created_by_user_id)
    VALUES (shop, DATE '2027-03-01', owner_id) RETURNING physical_inventory_id INTO count_id;
    INSERT INTO stock_control.physical_inventory_lines
        (physical_inventory_id, product_id, system_quantity, counted_quantity, unit_cost)
    VALUES (count_id, product, 10, 8, 100);

    SELECT due_on INTO STRICT due FROM stock_control.physical_inventory_schedule WHERE store_id = shop;
    IF due IS DISTINCT FROM DATE '2027-02-28'
       OR EXISTS (SELECT FROM stock_control.physical_inventory_schedule WHERE store_id = unplanned_shop)
       OR EXISTS (SELECT FROM sales.daily_profit_loss_with_shortages WHERE store_id = shop)
    THEN RAISE EXCEPTION 'Unexpected due date or premature loss.'; END IF;

    BEGIN
        UPDATE stock_control.physical_inventories SET closed_at = NOW() WHERE physical_inventory_id = count_id;
        RAISE EXCEPTION 'Expected incomplete closure rejection.';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'physical_inventories_closure_check' THEN RAISE; END IF;
    END;

    BEGIN
        UPDATE stock_control.physical_inventories
        SET closed_at = NOW(), closed_by_user_id = owner_id, result_amount = 75, result_direction = 'charge'
        WHERE physical_inventory_id = count_id;
        INSERT INTO inventory.stock_movements (store_id, product_id, movement_type, quantity, physical_inventory_id)
        VALUES (shop, product, 'physical_adjustment', 0, count_id);
        RAISE EXCEPTION 'Expected invalid movement rejection.';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'stock_movements_type_quantity_check' THEN RAISE; END IF;
    END;

    IF EXISTS (SELECT FROM stock_control.physical_inventory_results WHERE physical_inventory_id = count_id)
       OR EXISTS (SELECT FROM inventory.stock_movements WHERE physical_inventory_id = count_id)
    THEN RAISE EXCEPTION 'Failed adjustment left a partial closure.'; END IF;

    UPDATE stock_control.physical_inventories
    SET closed_at = NOW(), closed_by_user_id = owner_id, result_amount = 75, result_direction = 'charge', notes = 'Reviewed'
    WHERE physical_inventory_id = count_id AND closed_at IS NULL;
    INSERT INTO inventory.stock_movements (store_id, product_id, movement_type, quantity, physical_inventory_id)
    VALUES (shop, product, 'physical_adjustment', -2, count_id);

    UPDATE stock_control.physical_inventories SET result_amount = 99
    WHERE physical_inventory_id = count_id AND closed_at IS NULL;
    IF FOUND THEN RAISE EXCEPTION 'A retry modified the closure.'; END IF;
    BEGIN
        INSERT INTO inventory.stock_movements (store_id, product_id, movement_type, quantity, physical_inventory_id)
        VALUES (shop, product, 'physical_adjustment', -2, count_id);
        RAISE EXCEPTION 'Expected duplicate adjustment rejection.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS rejected_constraint = CONSTRAINT_NAME;
        IF rejected_constraint <> 'stock_movements_physical_adjustment_key' THEN RAISE; END IF;
    END;

    IF NOT EXISTS (SELECT FROM stock_control.physical_inventory_results
                   WHERE physical_inventory_id = count_id AND result_amount = 75
                     AND result_direction = 'charge' AND notes = 'Reviewed')
       OR NOT EXISTS (SELECT FROM sales.daily_profit_loss_with_shortages
                      WHERE store_id = shop AND product_id = product AND shortage_loss = 200 AND net_result = -200)
       OR (SELECT due_on FROM stock_control.physical_inventory_schedule WHERE store_id = shop)
           IS DISTINCT FROM DATE '2027-09-01'
    THEN RAISE EXCEPTION 'Unexpected closure result, shortage cost or next cycle.'; END IF;

    SELECT notification_type_id INTO STRICT alert_type FROM audit.notification_types WHERE code = 'physical_inventory_due';
    INSERT INTO audit.notifications (notification_type_id, store_id, message, physical_inventory_due_on)
    VALUES (alert_type, shop, 'Physical inventory due', due)
    ON CONFLICT (store_id, physical_inventory_due_on) DO NOTHING RETURNING notification_id INTO STRICT alert;
    INSERT INTO audit.notification_recipients (notification_id, user_id) VALUES (alert, owner_id);
    INSERT INTO audit.notifications (notification_type_id, store_id, message, physical_inventory_due_on)
    VALUES (alert_type, shop, 'Physical inventory due', due)
    ON CONFLICT (store_id, physical_inventory_due_on) DO NOTHING;
    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 0 THEN RAISE EXCEPTION 'Reminder retry was not deduplicated.'; END IF;
END;
$test$;
ROLLBACK;
