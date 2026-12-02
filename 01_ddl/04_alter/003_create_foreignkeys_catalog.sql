ALTER TABLE catalog.products -- producto
    ADD CONSTRAINT products_category_id_fkey FOREIGN KEY (category_id)
        REFERENCES catalog.categories (category_id);
