ALTER TABLE stores.sellers DROP CONSTRAINT sellers_store_id_fkey;

ALTER TABLE audit.audit_log DROP CONSTRAINT audit_log_store_id_fkey;
ALTER TABLE identity.users DROP CONSTRAINT users_store_id_fkey;
