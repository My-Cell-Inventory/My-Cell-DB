ALTER TABLE after_sales.claims -- reclamo de posventa
    ADD CONSTRAINT claims_sale_line_fkey FOREIGN KEY (sale_number, returned_product_id)
        REFERENCES sales.sale_lines (sale_number, product_id),
    ADD CONSTRAINT claims_delivered_product_fkey FOREIGN KEY (delivered_product_id)
        REFERENCES catalog.products (product_id),
    ADD CONSTRAINT claims_recorded_by_fkey FOREIGN KEY (recorded_by_user_id)
        REFERENCES identity.users (user_id);

ALTER TABLE inventory.stock_movements -- movimiento de inventario
    ADD CONSTRAINT stock_movements_after_sales_fkey FOREIGN KEY (after_sales_id)
        REFERENCES after_sales.claims (after_sales_id);

ALTER TABLE sales.cash_movements -- movimiento de caja
    DROP CONSTRAINT cash_movements_after_sales_id_check,
    ADD CONSTRAINT cash_movements_after_sales_fkey FOREIGN KEY (after_sales_id)
        REFERENCES after_sales.claims (after_sales_id);
