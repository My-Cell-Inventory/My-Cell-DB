ALTER TABLE inventory.stock_receipts -- carga de mercancía
    ADD CONSTRAINT stock_receipts_supplier_id_fkey FOREIGN KEY (supplier_id) REFERENCES inventory.suppliers (supplier_id),
    ADD CONSTRAINT stock_receipts_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores.stores (store_id),
    ADD CONSTRAINT stock_receipts_registered_by_fkey FOREIGN KEY (registered_by_user_id) REFERENCES identity.users (user_id),
    ADD CONSTRAINT stock_receipts_voided_by_fkey FOREIGN KEY (voided_by_user_id) REFERENCES identity.users (user_id);

ALTER TABLE inventory.stock_receipt_lines -- línea de carga
    ADD CONSTRAINT stock_receipt_lines_receipt_id_fkey FOREIGN KEY (receipt_id) REFERENCES inventory.stock_receipts (receipt_id),
    ADD CONSTRAINT stock_receipt_lines_product_id_fkey FOREIGN KEY (product_id) REFERENCES catalog.products (product_id);

ALTER TABLE inventory.stock_movements -- movimiento de inventario
    ADD CONSTRAINT stock_movements_product_id_fkey FOREIGN KEY (product_id) REFERENCES catalog.products (product_id),
    ADD CONSTRAINT stock_movements_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores.stores (store_id),
    ADD CONSTRAINT stock_movements_receipt_store_fkey FOREIGN KEY (receipt_id, store_id)
        REFERENCES inventory.stock_receipts (receipt_id, store_id),
    ADD CONSTRAINT stock_movements_receipt_line_fkey FOREIGN KEY (receipt_id, product_id)
        REFERENCES inventory.stock_receipt_lines (receipt_id, product_id);

ALTER TABLE inventory.stock_receipts -- carga de mercancía
    DROP CONSTRAINT stock_receipts_type_check,
    ADD CONSTRAINT stock_receipts_type_check CHECK (
        (receipt_type = 'manual' AND supplier_id IS NOT NULL) OR receipt_type = 'initial'
    );
