ALTER TABLE inventory.stock_receipts -- carga de mercancía
    DROP CONSTRAINT stock_receipts_type_check,
    ADD CONSTRAINT stock_receipts_type_check CHECK (receipt_type = 'manual' AND supplier_id IS NOT NULL);

ALTER TABLE inventory.stock_movements -- movimiento de inventario
    DROP CONSTRAINT stock_movements_receipt_line_fkey,
    DROP CONSTRAINT stock_movements_receipt_store_fkey,
    DROP CONSTRAINT stock_movements_store_id_fkey,
    DROP CONSTRAINT stock_movements_product_id_fkey;

ALTER TABLE inventory.stock_receipt_lines -- línea de carga
    DROP CONSTRAINT stock_receipt_lines_product_id_fkey,
    DROP CONSTRAINT stock_receipt_lines_receipt_id_fkey;

ALTER TABLE inventory.stock_receipts -- carga de mercancía
    DROP CONSTRAINT stock_receipts_voided_by_fkey,
    DROP CONSTRAINT stock_receipts_registered_by_fkey,
    DROP CONSTRAINT stock_receipts_store_id_fkey,
    DROP CONSTRAINT stock_receipts_supplier_id_fkey;
