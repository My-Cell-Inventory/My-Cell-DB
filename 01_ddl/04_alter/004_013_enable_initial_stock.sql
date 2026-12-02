ALTER TABLE inventory.stock_receipts -- carga de mercancía
    DROP CONSTRAINT stock_receipts_type_check,
    ADD CONSTRAINT stock_receipts_type_check CHECK (
        (receipt_type = 'manual' AND supplier_id IS NOT NULL) OR receipt_type = 'initial'
    );
