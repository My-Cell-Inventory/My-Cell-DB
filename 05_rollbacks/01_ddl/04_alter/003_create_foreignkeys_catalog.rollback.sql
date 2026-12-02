ALTER TABLE catalog.price_margin_history -- historial de precio y margen
    DROP CONSTRAINT price_margin_history_changed_by_user_id_fkey,
    DROP CONSTRAINT price_margin_history_category_id_fkey,
    DROP CONSTRAINT price_margin_history_product_id_fkey;

ALTER TABLE catalog.product_store_costs -- costo de producto por local
    DROP CONSTRAINT product_store_costs_store_id_fkey,
    DROP CONSTRAINT product_store_costs_product_id_fkey;

ALTER TABLE catalog.products DROP CONSTRAINT products_category_id_fkey;
