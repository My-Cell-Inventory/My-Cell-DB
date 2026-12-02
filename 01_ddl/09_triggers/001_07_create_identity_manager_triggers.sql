CREATE FUNCTION identity.sync_manager_store_slot() RETURNS trigger
LANGUAGE plpgsql AS $function$
DECLARE
    previous_slot BIGINT;
BEGIN
    IF TG_OP = 'UPDATE' THEN previous_slot := OLD.manager_store_id; END IF;
    NEW.manager_store_id := NULL;

    IF NEW.is_active AND NEW.deleted_at IS NULL AND EXISTS (
        SELECT 1 FROM identity.user_roles AS ur JOIN identity.roles AS r USING (role_id)
        WHERE ur.user_id = NEW.user_id AND r.name = 'manager'
          AND ur.deleted_at IS NULL AND r.deleted_at IS NULL
    ) THEN
        IF NEW.store_id IS NULL THEN
            RAISE EXCEPTION 'An active manager requires a store.' USING ERRCODE = '23514';
        END IF;
        IF previous_slot IS DISTINCT FROM NEW.store_id THEN
            PERFORM 1 FROM stores.stores
            WHERE store_id = NEW.store_id AND is_active AND deleted_at IS NULL
            FOR SHARE;
            IF NOT FOUND AND EXISTS (SELECT 1 FROM stores.stores WHERE store_id = NEW.store_id) THEN
                RAISE EXCEPTION 'A manager can only be assigned to an active store.' USING ERRCODE = '23514';
            END IF;
        END IF;
        NEW.manager_store_id := NEW.store_id;
    END IF;
    RETURN NEW;
END;
$function$;

CREATE TRIGGER sync_manager_store_slot
    BEFORE INSERT OR UPDATE ON identity.users
    FOR EACH ROW EXECUTE FUNCTION identity.sync_manager_store_slot();

CREATE FUNCTION identity.refresh_manager_store_slot() RETURNS trigger
LANGUAGE plpgsql AS $function$
BEGIN
    IF TG_OP <> 'INSERT' THEN
        UPDATE identity.users SET manager_store_id = manager_store_id WHERE user_id = OLD.user_id;
    END IF;
    IF TG_OP = 'INSERT' OR (TG_OP = 'UPDATE' AND NEW.user_id <> OLD.user_id) THEN
        UPDATE identity.users SET manager_store_id = manager_store_id WHERE user_id = NEW.user_id;
    END IF;
    RETURN NULL;
END;
$function$;

CREATE TRIGGER refresh_manager_store_slot
    AFTER INSERT OR DELETE OR UPDATE OF user_id, role_id, deleted_at ON identity.user_roles
    FOR EACH ROW EXECUTE FUNCTION identity.refresh_manager_store_slot();

CREATE FUNCTION identity.guard_manager_role_catalog() RETURNS trigger
LANGUAGE plpgsql AS $function$
BEGIN
    IF (OLD.name = 'manager' OR NEW.name = 'manager')
       AND (OLD.name IS DISTINCT FROM NEW.name OR OLD.deleted_at IS DISTINCT FROM NEW.deleted_at)
    THEN
        RAISE EXCEPTION 'The manager role cannot change type or deletion state after it is seeded.'
            USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$function$;

CREATE TRIGGER guard_manager_role_catalog
    BEFORE UPDATE OF name, deleted_at ON identity.roles
    FOR EACH ROW EXECUTE FUNCTION identity.guard_manager_role_catalog();
