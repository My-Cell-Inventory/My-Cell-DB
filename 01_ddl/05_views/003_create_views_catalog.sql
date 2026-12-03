CREATE VIEW catalog.manager_catalog AS
SELECT name, sale_price
FROM catalog.products
WHERE is_active AND deleted_at IS NULL AND sale_price IS NOT NULL;
