ALTER TABLE identity.user_roles DISABLE TRIGGER guard_principal_role;

DELETE FROM identity.user_roles
WHERE user_id = (
    SELECT user_id
    FROM identity.users
    WHERE document_number = '1076505530'
);

DELETE FROM identity.users
WHERE document_number = '1076505530';

ALTER TABLE identity.user_roles ENABLE TRIGGER guard_principal_role;
