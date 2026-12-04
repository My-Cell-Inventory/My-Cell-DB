ALTER TABLE inventory.stock_movements DROP CONSTRAINT stock_movements_damage_fkey;
ALTER TABLE stock_control.damages
    DROP CONSTRAINT damages_recorded_by_user_id_fkey,
    DROP CONSTRAINT damages_seller_store_fkey,
    DROP CONSTRAINT damages_product_id_fkey,
    DROP CONSTRAINT damages_store_id_fkey;
