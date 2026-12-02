CREATE UNIQUE INDEX users_one_active_manager_per_store
    ON identity.users (manager_store_id) WHERE manager_store_id IS NOT NULL;
