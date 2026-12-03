ALTER TABLE catalog.products -- producto
    ADD CONSTRAINT products_category_id_fkey FOREIGN KEY (category_id)
        REFERENCES catalog.categories (category_id);

ALTER TABLE catalog.product_store_costs -- costo de producto por local
    ADD CONSTRAINT product_store_costs_product_id_fkey
        FOREIGN KEY (product_id) REFERENCES catalog.products (product_id),
    ADD CONSTRAINT product_store_costs_store_id_fkey
        FOREIGN KEY (store_id) REFERENCES stores.stores (store_id);

ALTER TABLE catalog.price_margin_history -- historial de precio y margen
    ADD CONSTRAINT price_margin_history_product_id_fkey
        FOREIGN KEY (product_id) REFERENCES catalog.products (product_id),
    ADD CONSTRAINT price_margin_history_category_id_fkey
        FOREIGN KEY (category_id) REFERENCES catalog.categories (category_id),
    ADD CONSTRAINT price_margin_history_changed_by_user_id_fkey
        FOREIGN KEY (changed_by_user_id) REFERENCES identity.users (user_id);
