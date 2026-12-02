ALTER TABLE identity.users -- usuario
    ADD CONSTRAINT users_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores.stores (store_id);

ALTER TABLE audit.audit_log -- bitácora
    ADD CONSTRAINT audit_log_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores.stores (store_id);

ALTER TABLE stores.sellers -- vendedor
    ADD CONSTRAINT sellers_store_id_fkey FOREIGN KEY (store_id) REFERENCES stores.stores (store_id);
