DO $test$
BEGIN
    BEGIN
        INSERT INTO sales.sale_lines (sale_number, product_id, quantity, unit_price, unit_cost, warranty_expires_on)
        SELECT -1, product_id, 1, 50, 30, CURRENT_DATE
        FROM catalog.products WHERE name = 'HU-034 Product';
        RAISE EXCEPTION 'Expected restored sale foreign key to reject an orphan.';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO inventory.stock_receipt_lines (receipt_id, product_id, quantity, unit_cost)
        SELECT -1, product_id, 1, 30
        FROM catalog.products WHERE name = 'HU-034 Product';
        RAISE EXCEPTION 'Expected restored receipt foreign key to reject an orphan.';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;
END;
$test$;
