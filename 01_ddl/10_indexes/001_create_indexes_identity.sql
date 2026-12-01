CREATE UNIQUE INDEX user_roles_single_principal
    ON identity.user_roles (is_principal) WHERE is_principal;
