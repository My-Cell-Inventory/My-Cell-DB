CREATE UNIQUE INDEX stock_receipts_one_active_initial_per_store
    ON inventory.stock_receipts (store_id)
    WHERE receipt_type = 'initial' AND voided_at IS NULL;
