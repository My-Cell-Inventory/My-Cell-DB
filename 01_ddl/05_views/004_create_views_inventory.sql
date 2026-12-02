CREATE VIEW inventory.stock_receipt_totals AS
SELECT r.receipt_id, r.supplier_id, r.store_id, r.document_number, r.document_date, r.registered_at,
       r.voided_at, COALESCE(SUM(l.quantity * l.unit_cost), 0) AS receipt_total
FROM inventory.stock_receipts AS r
LEFT JOIN inventory.stock_receipt_lines AS l ON l.receipt_id = r.receipt_id
GROUP BY r.receipt_id;

CREATE VIEW inventory.stock_balances AS
SELECT m.product_id, m.store_id, SUM(m.quantity) AS quantity_on_hand
FROM inventory.stock_movements AS m
GROUP BY m.product_id, m.store_id;
