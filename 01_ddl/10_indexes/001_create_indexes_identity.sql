CREATE UNIQUE INDEX user_roles_single_principal
    ON identity.user_roles (is_principal) WHERE is_principal;

CREATE UNIQUE INDEX users_one_active_manager_per_store
    ON identity.users (manager_store_id) WHERE manager_store_id IS NOT NULL;
