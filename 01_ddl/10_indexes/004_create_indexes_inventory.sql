CREATE UNIQUE INDEX suppliers_normalized_name_key
    ON inventory.suppliers ((catalog.normalize_product_name(name)) COLLATE "C");

CREATE UNIQUE INDEX stock_receipts_active_document_key
    ON inventory.stock_receipts (supplier_id, document_number)
    WHERE document_number IS NOT NULL AND voided_at IS NULL;
