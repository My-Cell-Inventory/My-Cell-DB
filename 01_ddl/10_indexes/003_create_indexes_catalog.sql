CREATE UNIQUE INDEX products_normalized_name_key
    ON catalog.products ((catalog.normalize_product_name(name)) COLLATE "C");
