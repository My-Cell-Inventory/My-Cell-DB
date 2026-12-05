DO $fixture$
DECLARE
    actor BIGINT;
    shop BIGINT;
    item BIGINT;
    payment SMALLINT;
    receipt BIGINT;
    sale_id BIGINT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu034', 'Test', 'Owner', 'hu034@example.test', 'fixture-only') RETURNING user_id INTO actor;
    INSERT INTO stores.stores (name) VALUES ('HU-034 Recovery Store') RETURNING store_id INTO shop;
    INSERT INTO catalog.products (name) VALUES ('HU-034 Product') RETURNING product_id INTO item;
    SELECT payment_method_id INTO STRICT payment FROM sales.payment_methods WHERE name = 'cash';

    INSERT INTO inventory.stock_receipts (receipt_type, store_id, registered_by_user_id)
    VALUES ('initial', shop, actor) RETURNING receipt_id INTO receipt;
    INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
    VALUES (receipt, item, 5, 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, receipt_id)
    VALUES (item, shop, 'receipt', 5, receipt);

    INSERT INTO sales.sales (store_id, user_id, payment_method_id)
    VALUES (shop, actor, payment) RETURNING sale_number INTO sale_id;
    INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
    VALUES (sale_id, item, 2, 50, 30, CURRENT_DATE + 30);
    INSERT INTO inventory.stock_movements (product_id, store_id, movement_type, quantity, sale_number)
    VALUES (item, shop, 'sale', -2, sale_id);
    INSERT INTO sales.cash_movements (store_id, movement_type, amount, payment_method_id, sale_number, recorded_by_user_id)
    VALUES (shop, 'income', 100, payment, sale_id, actor);
END;
$fixture$;
