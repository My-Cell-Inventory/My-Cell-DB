CREATE FUNCTION identity.guard_principal_role() RETURNS trigger
LANGUAGE plpgsql AS $function$
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        IF OLD.is_principal THEN
            IF TG_OP = 'DELETE' THEN
                RAISE EXCEPTION 'The principal role cannot be removed.' USING ERRCODE = '23514';
            END IF;
            IF NEW.user_id <> OLD.user_id OR NEW.role_id <> OLD.role_id
                OR NOT NEW.is_principal OR NEW.deleted_at IS NOT NULL THEN
                RAISE EXCEPTION 'The principal role cannot be changed.' USING ERRCODE = '23514';
            END IF;
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;

    IF NEW.is_principal THEN
        PERFORM 1 FROM identity.users AS u
        JOIN identity.roles AS r ON r.role_id = NEW.role_id
        WHERE u.user_id = NEW.user_id AND u.is_active AND u.deleted_at IS NULL
          AND r.name = 'owner' AND r.deleted_at IS NULL AND NEW.deleted_at IS NULL
        FOR UPDATE OF u;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'The principal must be an active owner.' USING ERRCODE = '23514';
        END IF;
    END IF;
    RETURN NEW;
END;
$function$;

CREATE TRIGGER guard_principal_role
    BEFORE INSERT OR UPDATE OR DELETE ON identity.user_roles
    FOR EACH ROW EXECUTE FUNCTION identity.guard_principal_role();

CREATE FUNCTION identity.guard_principal_account() RETURNS trigger
LANGUAGE plpgsql AS $function$
BEGIN
    IF (NOT NEW.is_active OR NEW.deleted_at IS NOT NULL)
        AND EXISTS (SELECT 1 FROM identity.user_roles WHERE user_id = OLD.user_id AND is_principal) THEN
        RAISE EXCEPTION 'The principal account cannot be disabled.' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$function$;

CREATE TRIGGER guard_principal_account
    BEFORE UPDATE OF is_active, deleted_at ON identity.users
    FOR EACH ROW EXECUTE FUNCTION identity.guard_principal_account();

CREATE FUNCTION identity.guard_module_grant() RETURNS trigger
LANGUAGE plpgsql AS $function$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM identity.user_roles AS ur
        JOIN identity.roles AS r USING (role_id)
        WHERE ur.user_id = NEW.user_id AND r.name = 'owner'
          AND NOT ur.is_principal AND ur.deleted_at IS NULL AND r.deleted_at IS NULL
    ) OR NOT EXISTS (
        SELECT 1 FROM identity.user_roles AS ur
        JOIN identity.users AS u USING (user_id)
        WHERE ur.user_id = NEW.granted_by AND ur.is_principal AND ur.deleted_at IS NULL
          AND u.is_active AND u.deleted_at IS NULL
    ) THEN
        RAISE EXCEPTION 'Only the principal may grant modules to a secondary owner.'
            USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$function$;

CREATE TRIGGER guard_module_grant
    BEFORE INSERT OR UPDATE OF user_id, module_id, granted_by ON identity.user_modules
    FOR EACH ROW EXECUTE FUNCTION identity.guard_module_grant();
