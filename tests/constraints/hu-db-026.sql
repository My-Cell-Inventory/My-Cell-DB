\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
    actor BIGINT;
    owner_id BIGINT;
    shop BIGINT;
    original BIGINT;
    replacement BIGINT;
    payment SMALLINT;
    receipt BIGINT;
    target_sale BIGINT;
    other_shop BIGINT;
    other_sale BIGINT;
    seller BIGINT;
    damage BIGINT;
    alert BIGINT;

    constraint_hit TEXT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu026-m', 'Test', 'Manager', 'hu026-m@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu026-o', 'Test', 'Owner', 'hu026-o@example.test', 'fixture-only') RETURNING user_id INTO owner_id;
    INSERT INTO stores.stores (name) VALUES ('HU-026 Store') RETURNING store_id INTO shop;
    INSERT INTO catalog.products (name) VALUES ('HU-026 Original') RETURNING product_id INTO original;
    INSERT INTO catalog.products (name) VALUES ('HU-026 Replacement') RETURNING product_id INTO replacement;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';

    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', shop, actor) RETURNING receipt_id INTO receipt;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (receipt, replacement, 2, 30), (receipt, original, 5, 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (replacement, shop, 'receipt', 2, receipt), (original, shop, 'receipt', 5, receipt);
    INSERT INTO sales.sales (store_id, user_id, payment_method_id)
    VALUES (shop, actor, payment) RETURNING sale_number INTO target_sale;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (target_sale, original, 2, 50, 30, CURRENT_DATE + 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
    VALUES (original, shop, 'sale', -2, target_sale);

    INSERT INTO stores.stores (name) VALUES ('HU-026 Other Store') RETURNING store_id INTO other_shop;
    INSERT INTO stores.sellers (store_id, name) VALUES (shop, 'Fixture Seller') RETURNING seller_id INTO seller;
    BEGIN
        INSERT INTO stock_control.damages (store_id, product_id, seller_id, quantity, unit_cost, damage_date, recorded_by_user_id)
        VALUES (other_shop, original, seller, 1, 100, CURRENT_DATE, actor);
        RAISE EXCEPTION 'Expected wrong-store seller rejection.';
    EXCEPTION WHEN foreign_key_violation THEN
        GET STACKED DIAGNOSTICS constraint_hit = CONSTRAINT_NAME;
        IF constraint_hit <> 'damages_seller_store_fkey' THEN RAISE; END IF;
    END;
    BEGIN
        INSERT INTO stock_control.damages (store_id, product_id, seller_id, quantity, unit_cost, damage_date, recorded_by_user_id)
        VALUES (shop, original, NULL, 1, 100, CURRENT_DATE, actor);
        RAISE EXCEPTION 'Expected missing seller rejection.';
    EXCEPTION WHEN not_null_violation THEN NULL;
    END;
    INSERT INTO stock_control.damages (store_id, product_id, seller_id, quantity, unit_cost, damage_date, recorded_by_user_id)
    VALUES (shop, original, seller, 1, 100, CURRENT_DATE, actor) RETURNING damage_id INTO damage;
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, damage_id)
    VALUES (original, shop, 'damage', -1, damage);
    INSERT INTO audit.notifications (notification_type_id, store_id, message)
    SELECT notification_type_id, shop, 'Damaged product by Fixture Seller'
    FROM audit.notification_types WHERE code = 'damaged_product' RETURNING notification_id INTO STRICT alert;
    INSERT INTO audit.notification_recipients (notification_id, user_id) VALUES (alert, owner_id);
    UPDATE stores.sellers SET is_active = FALSE WHERE seller_id = seller;

    INSERT INTO sales.sales (store_id, user_id, payment_method_id)
    VALUES (other_shop, actor, payment) RETURNING sale_number INTO other_sale;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (other_sale, original, 1, 50, 30, CURRENT_DATE + 30);
    INSERT INTO after_sales.claims (claim_type, sale_number, returned_product_id, quantity, recorded_by_user_id)
    VALUES ('exchange', target_sale, original, 1, actor), ('warranty', target_sale, original, 1, actor),
           ('warranty', other_sale, original, 1, actor);

    IF (SELECT quantity_on_hand FROM inventory.stock_balances WHERE store_id = shop AND product_id = original) IS DISTINCT FROM 2
       OR NOT EXISTS (SELECT FROM stock_control.damage_history WHERE damage_id = damage AND store_id = shop
                      AND loss_amount = 100 AND seller_name = 'Fixture Seller' AND damage_date = CURRENT_DATE)
       OR (SELECT count(DISTINCT claim_type) FROM after_sales.claim_history WHERE store_id = shop
           AND claim_date = (NOW() AT TIME ZONE 'America/Bogota')::date) <> 2
       OR (SELECT count(*) FROM after_sales.claim_history WHERE store_id = other_shop) <> 1
       OR NOT EXISTS (SELECT FROM audit.notification_recipients WHERE notification_id = alert AND user_id = owner_id)
    THEN RAISE EXCEPTION 'Unexpected damage, stock, alert or history.'; END IF;
END;
$test$;
ROLLBACK;
