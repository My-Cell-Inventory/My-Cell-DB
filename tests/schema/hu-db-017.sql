\set ON_ERROR_STOP on
BEGIN;
INSERT INTO catalog.products (name, sale_price, is_active, deleted_at, margin, minimum_stock)
VALUES ('HU-017 Ready', 125, TRUE, NULL, 20, 10),
       ('HU-017 Pending', NULL, TRUE, NULL, 20, 10),
       ('HU-017 Inactive', 125, FALSE, NULL, 20, 10),
       ('HU-017 Deleted', 125, TRUE, NOW(), 20, 10);
DO $test$
DECLARE
    projection TEXT[];
BEGIN
    SELECT array_agg(column_name::text ORDER BY ordinal_position) INTO projection
    FROM information_schema.columns
    WHERE table_schema = 'catalog' AND table_name = 'manager_catalog';
    IF projection IS DISTINCT FROM ARRAY['name', 'sale_price'] THEN
        RAISE EXCEPTION 'Expected only name and sale price.';
    END IF;
    IF (SELECT count(*) FROM catalog.manager_catalog WHERE name LIKE 'HU-017 %') <> 1
       OR NOT EXISTS (SELECT FROM catalog.manager_catalog WHERE name = 'HU-017 Ready' AND sale_price = 125)
    THEN RAISE EXCEPTION 'Expected only the active priced product.'; END IF;
END;
$test$;
ROLLBACK;
