ALTER TABLE sales.cash_closures -- cierre de caja
    DROP CONSTRAINT cash_closures_closed_by_user_id_fkey,
    DROP CONSTRAINT cash_closures_store_id_fkey;

ALTER TABLE inventory.stock_movements -- movimiento de inventario
    DROP CONSTRAINT stock_movements_sale_line_fkey, DROP CONSTRAINT stock_movements_sale_store_fkey,
    DROP CONSTRAINT stock_movements_enabled_source, DROP CONSTRAINT stock_movements_type_quantity_check,
    ADD CONSTRAINT stock_movements_enabled_source CHECK (receipt_id IS NOT NULL),
    ADD CONSTRAINT stock_movements_type_quantity_check CHECK (movement_type = 'receipt' AND quantity > 0);

ALTER TABLE sales.cash_movements -- movimiento de caja
    DROP CONSTRAINT cash_movements_recorded_by_user_id_fkey,
    DROP CONSTRAINT cash_movements_sale_number_store_id_fkey,
    DROP CONSTRAINT cash_movements_payment_method_id_fkey,
    DROP CONSTRAINT cash_movements_store_id_fkey;
ALTER TABLE sales.sale_lines -- línea de venta
    DROP CONSTRAINT sale_lines_product_id_fkey, DROP CONSTRAINT sale_lines_sale_number_fkey;
ALTER TABLE sales.sales -- venta
    DROP CONSTRAINT sales_voided_by_user_id_fkey, DROP CONSTRAINT sales_payment_method_id_fkey,
    DROP CONSTRAINT sales_seller_store_fkey, DROP CONSTRAINT sales_user_id_fkey, DROP CONSTRAINT sales_store_id_fkey;
ALTER TABLE stores.sellers -- vendedor
    DROP CONSTRAINT sellers_id_store_key;
