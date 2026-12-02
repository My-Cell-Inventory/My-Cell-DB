CREATE VIEW inventory.operating_inventory AS
SELECT b.store_id, b.product_id, p.name AS product_name, b.quantity_on_hand,
       c.average_cost, b.quantity_on_hand * c.average_cost AS inventory_value
FROM inventory.stock_balances AS b
JOIN catalog.products AS p USING (product_id)
LEFT JOIN catalog.product_store_costs AS c
    ON c.store_id = b.store_id AND c.product_id = b.product_id;
