CREATE VIEW sales.daily_sale_details AS
SELECT s.store_id, (s.sold_at AT TIME ZONE 'America/Bogota')::date AS business_date,
       s.sale_number, s.sold_at, p.name AS product_name,
       l.quantity, l.unit_price, l.quantity * l.unit_price AS line_total
FROM sales.sales AS s
JOIN sales.sale_lines AS l USING (sale_number)
JOIN catalog.products AS p USING (product_id)
WHERE s.voided_at IS NULL AND s.deleted_at IS NULL AND l.deleted_at IS NULL;

CREATE VIEW sales.daily_cash_summary AS
SELECT m.store_id, (m.recorded_at AT TIME ZONE 'America/Bogota')::date AS business_date,
       p.name AS payment_method,
       COALESCE(SUM(m.amount) FILTER (WHERE m.movement_type = 'income'), 0) AS income,
       COALESCE(SUM(m.amount) FILTER (WHERE m.movement_type = 'expense'), 0) AS expense,
       SUM(CASE WHEN m.movement_type = 'income' THEN m.amount ELSE -m.amount END) AS net_amount
FROM sales.cash_movements AS m
JOIN sales.payment_methods AS p USING (payment_method_id)
WHERE m.deleted_at IS NULL
GROUP BY m.store_id, (m.recorded_at AT TIME ZONE 'America/Bogota')::date, p.name;
