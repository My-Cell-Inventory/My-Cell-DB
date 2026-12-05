ALTER TABLE sales.cash_movements
    ADD CONSTRAINT cash_movements_after_sales_id_check CHECK (after_sales_id IS NULL),
    DROP CONSTRAINT cash_movements_after_sales_fkey;

ALTER TABLE inventory.stock_movements
    DROP CONSTRAINT stock_movements_after_sales_fkey;

ALTER TABLE after_sales.claims
    DROP CONSTRAINT claims_recorded_by_fkey,
    DROP CONSTRAINT claims_delivered_product_fkey,
    DROP CONSTRAINT claims_sale_line_fkey;
