\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    account_id BIGINT;
    active_session_id UUID;
    expired_session_id UUID;
    violated_constraint TEXT;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('00000000000000000001', 'Test', 'Owner', 'hu001@example.test', 'fixture-only')
    RETURNING user_id INTO account_id;

    INSERT INTO identity.sessions (user_id, expires_at)
    VALUES (account_id, CURRENT_TIMESTAMP + INTERVAL '30 minutes')
    RETURNING session_id INTO active_session_id;

    IF active_session_id IS NULL OR NOT EXISTS (
        SELECT 1 FROM identity.sessions
        WHERE session_id = active_session_id AND user_id = account_id
          AND last_activity_at = created_at AND expires_at > last_activity_at
          AND closed_at IS NULL
    ) THEN
        RAISE EXCEPTION 'A new session must have a UUID, a user and a future expiration.';
    END IF;

    UPDATE identity.sessions
    SET closed_at = CURRENT_TIMESTAMP, close_reason = 'logout'
    WHERE session_id = active_session_id;

    IF NOT EXISTS (
        SELECT 1 FROM identity.sessions
        WHERE session_id = active_session_id AND user_id = account_id
          AND closed_at = CURRENT_TIMESTAMP AND close_reason = 'logout'
    ) THEN
        RAISE EXCEPTION 'The session closure must be recorded.';
    END IF;

    INSERT INTO identity.sessions (user_id, created_at, last_activity_at, expires_at)
    VALUES (account_id, CURRENT_TIMESTAMP - INTERVAL '60 minutes',
            CURRENT_TIMESTAMP - INTERVAL '60 minutes', CURRENT_TIMESTAMP - INTERVAL '30 minutes')
    RETURNING session_id INTO expired_session_id;

    IF EXISTS (
        SELECT 1 FROM identity.sessions
        WHERE session_id IN (active_session_id, expired_session_id)
          AND closed_at IS NULL AND expires_at > CURRENT_TIMESTAMP
    ) THEN
        RAISE EXCEPTION 'Closed and expired sessions must fail the active-session predicate.';
    END IF;

    BEGIN
        INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
        VALUES ('00000000000000000001', 'Test', 'Duplicate', 'other@example.test', 'fixture-only');
        RAISE EXCEPTION 'Expected duplicate document rejection.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'users_document_number_key' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
        VALUES ('00000000000000000002', 'Test', 'Duplicate', 'hu001@example.test', 'fixture-only');
        RAISE EXCEPTION 'Expected duplicate email rejection.';
    EXCEPTION WHEN unique_violation THEN
        GET STACKED DIAGNOSTICS violated_constraint = CONSTRAINT_NAME;
        IF violated_constraint <> 'users_email_key' THEN RAISE; END IF;
    END;

    BEGIN
        INSERT INTO identity.sessions (user_id, expires_at)
        VALUES (-1, CURRENT_TIMESTAMP + INTERVAL '30 minutes');
        RAISE EXCEPTION 'Expected orphan session rejection.';
    EXCEPTION WHEN foreign_key_violation THEN
        NULL;
    END;
END;
$test$;

ROLLBACK;
