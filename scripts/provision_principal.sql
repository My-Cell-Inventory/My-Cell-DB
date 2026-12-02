\set ON_ERROR_STOP on
\getenv document MYCELL_PRINCIPAL_DOCUMENT
\getenv first_names MYCELL_PRINCIPAL_FIRST_NAMES
\getenv last_names MYCELL_PRINCIPAL_LAST_NAMES
\getenv email MYCELL_PRINCIPAL_EMAIL
\getenv password_hash MYCELL_PRINCIPAL_PASSWORD_HASH

BEGIN;
CREATE TEMP TABLE principal_input ON COMMIT DROP AS
SELECT :'document' AS document, :'first_names' AS first_names,
       :'last_names' AS last_names, :'email' AS email, :'password_hash' AS password_hash;

DO $provision$
DECLARE
    input principal_input%ROWTYPE;
    current_principal TEXT;
    principal_id BIGINT;
BEGIN
    SELECT * INTO STRICT input FROM principal_input;
    IF btrim(input.document) = '' OR btrim(input.first_names) = ''
        OR btrim(input.last_names) = '' OR btrim(input.email) = ''
        OR btrim(input.password_hash) = '' THEN
        RAISE EXCEPTION 'All principal inputs are required.';
    END IF;

    PERFORM pg_advisory_xact_lock(283918, 2);
    SELECT u.document_number INTO current_principal
    FROM identity.users AS u JOIN identity.user_roles AS ur USING (user_id)
    WHERE ur.is_principal;

    IF FOUND THEN
        IF current_principal <> input.document THEN
            RAISE EXCEPTION 'A different principal is already provisioned.';
        END IF;
        RETURN;
    END IF;

    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash, created_by)
    VALUES (input.document, input.first_names, input.last_names, input.email, input.password_hash, 'bootstrap')
    RETURNING user_id INTO principal_id;

    INSERT INTO identity.user_roles (user_id, role_id, is_principal, created_by)
    VALUES (principal_id, (SELECT role_id FROM identity.roles WHERE name = 'owner'), TRUE, 'bootstrap');
END;
$provision$;
COMMIT;
