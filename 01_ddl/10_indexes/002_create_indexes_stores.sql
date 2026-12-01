CREATE INDEX sellers_active_by_store_idx ON stores.sellers (store_id, name, seller_id)
    WHERE is_active AND deleted_at IS NULL;
