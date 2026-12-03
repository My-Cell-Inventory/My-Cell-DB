-- Provide a composite reference to enforce the seller's store.
ALTER TABLE stores.sellers -- vendedor
    ADD CONSTRAINT sellers_id_store_key UNIQUE (seller_id, store_id);

ALTER TABLE sales.sales -- venta
    ADD FOREIGN KEY (store_id) REFERENCES stores.stores (store_id),
    ADD FOREIGN KEY (user_id) REFERENCES identity.users (user_id),
    ADD CONSTRAINT sales_seller_store_fkey FOREIGN KEY (seller_id, store_id) REFERENCES stores.sellers (seller_id, store_id),
    ADD FOREIGN KEY (payment_method_id) REFERENCES sales.payment_methods (payment_method_id),
    ADD FOREIGN KEY (voided_by_user_id) REFERENCES identity.users (user_id);

ALTER TABLE sales.sale_lines -- línea de venta
    ADD FOREIGN KEY (sale_number) REFERENCES sales.sales (sale_number),
    ADD FOREIGN KEY (product_id) REFERENCES catalog.products (product_id);

ALTER TABLE sales.cash_movements -- movimiento de caja
    ADD FOREIGN KEY (store_id) REFERENCES stores.stores (store_id),
    ADD FOREIGN KEY (payment_method_id) REFERENCES sales.payment_methods (payment_method_id),
    ADD FOREIGN KEY (sale_number, store_id) REFERENCES sales.sales (sale_number, store_id),
    ADD FOREIGN KEY (recorded_by_user_id) REFERENCES identity.users (user_id);

ALTER TABLE inventory.stock_movements -- movimiento de inventario
    DROP CONSTRAINT stock_movements_enabled_source,
    DROP CONSTRAINT stock_movements_type_quantity_check,
    ADD CONSTRAINT stock_movements_enabled_source CHECK (receipt_id IS NOT NULL OR sale_number IS NOT NULL),
    ADD CONSTRAINT stock_movements_type_quantity_check CHECK (
        (movement_type = 'receipt' AND quantity > 0 AND receipt_id IS NOT NULL)
        OR (movement_type = 'sale' AND quantity < 0 AND sale_number IS NOT NULL)
    ),
    ADD CONSTRAINT stock_movements_sale_store_fkey FOREIGN KEY (sale_number, store_id)
        REFERENCES sales.sales (sale_number, store_id),
    ADD CONSTRAINT stock_movements_sale_line_fkey FOREIGN KEY (sale_number, product_id)
        REFERENCES sales.sale_lines (sale_number, product_id);

ALTER TABLE sales.cash_closures -- cierre de caja
    ADD CONSTRAINT cash_closures_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores.stores (store_id),
    ADD CONSTRAINT cash_closures_closed_by_user_id_fkey FOREIGN KEY (closed_by_user_id) REFERENCES identity.users (user_id);
