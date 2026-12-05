ALTER TABLE stock_control.damages -- dañado
    ADD FOREIGN KEY (store_id) REFERENCES stores.stores (store_id),
    ADD FOREIGN KEY (product_id) REFERENCES catalog.products (product_id),
    ADD CONSTRAINT damages_seller_store_fkey FOREIGN KEY (seller_id, store_id)
        REFERENCES stores.sellers (seller_id, store_id),
    ADD FOREIGN KEY (recorded_by_user_id) REFERENCES identity.users (user_id);

ALTER TABLE inventory.stock_movements -- movimiento de inventario
    ADD CONSTRAINT stock_movements_damage_fkey FOREIGN KEY (damage_id, store_id, product_id)
        REFERENCES stock_control.damages (damage_id, store_id, product_id);
