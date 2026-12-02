\set ON_ERROR_STOP on
BEGIN;

DO $test$
DECLARE
    account_id BIGINT;
    valid_code_id BIGINT;
    invalid_code_id BIGINT;
    changed_rows INTEGER;
BEGIN
    INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash)
    VALUES ('test-hu005', 'Test', 'Account', 'hu005@example.test', 'original-fixture-hash')
    RETURNING user_id INTO account_id;

    INSERT INTO identity.verification_codes (user_id, code_hash, expires_at)
    VALUES (account_id, 'valid-fixture-hash', NOW() + INTERVAL '10 minutes')
    RETURNING verification_code_id INTO valid_code_id;
    INSERT INTO identity.verification_codes (user_id, code_hash, created_at, expires_at, attempts, used_at)
    VALUES
        (account_id, 'expired-fixture-hash', NOW() - INTERVAL '20 minutes', NOW() - INTERVAL '10 minutes', 0, NULL),
        (account_id, 'exhausted-fixture-hash', NOW(), NOW() + INTERVAL '10 minutes', 5, NULL),
        (account_id, 'consumed-fixture-hash', NOW(), NOW() + INTERVAL '10 minutes', 0, NOW());

    -- This predicate models the storage contract after code verification. Five is a fixture limit.
    FOR invalid_code_id IN
        SELECT verification_code_id FROM identity.verification_codes
        WHERE user_id = account_id AND verification_code_id <> valid_code_id
    LOOP
        WITH consumed AS (
            UPDATE identity.verification_codes SET used_at = NOW()
            WHERE verification_code_id = invalid_code_id AND user_id = account_id
              AND used_at IS NULL AND expires_at > NOW() AND attempts < 5
            RETURNING user_id
        )
        UPDATE identity.users SET password_hash = 'unexpected-fixture-hash'
        WHERE user_id IN (SELECT user_id FROM consumed);
        GET DIAGNOSTICS changed_rows = ROW_COUNT;
        IF changed_rows <> 0 THEN RAISE EXCEPTION 'Invalid code changed the account.'; END IF;
    END LOOP;

    IF NOT EXISTS (
        SELECT 1 FROM identity.users WHERE user_id = account_id AND password_hash = 'original-fixture-hash'
    ) THEN RAISE EXCEPTION 'Invalid codes must leave the password hash unchanged.'; END IF;

    WITH consumed AS (
        UPDATE identity.verification_codes SET used_at = NOW()
        WHERE verification_code_id = valid_code_id AND user_id = account_id
          AND used_at IS NULL AND expires_at > NOW() AND attempts < 5
        RETURNING user_id
    )
    UPDATE identity.users SET password_hash = 'new-fixture-hash'
    WHERE user_id IN (SELECT user_id FROM consumed);
    IF NOT EXISTS (
        SELECT 1 FROM identity.users AS u JOIN identity.verification_codes AS c USING (user_id)
        WHERE c.verification_code_id = valid_code_id AND c.used_at = NOW()
          AND u.password_hash = 'new-fixture-hash'
    ) THEN RAISE EXCEPTION 'Expected atomic password reset and code consumption.'; END IF;

    BEGIN
        INSERT INTO identity.verification_codes (user_id, code_hash, expires_at, attempts)
        VALUES (account_id, 'negative-fixture-hash', NOW() + INTERVAL '10 minutes', -1);
        RAISE EXCEPTION 'Expected negative attempts rejection.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO identity.verification_codes (user_id, code_hash, expires_at)
        VALUES (account_id, 'invalid-time-fixture-hash', NOW());
        RAISE EXCEPTION 'Expected invalid expiration rejection.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    INSERT INTO audit.smtp_configuration
        (recipient_email, smtp_host, smtp_port, smtp_username, smtp_password_encrypted, use_tls, updated_by_user_id)
    VALUES ('alerts@example.test', 'smtp.example.test', 587, 'fixture', 'fixture-ciphertext', TRUE, account_id);
    IF NOT EXISTS (SELECT 1 FROM audit.smtp_configuration WHERE configuration_id = 1) THEN
        RAISE EXCEPTION 'Expected singleton SMTP configuration.';
    END IF;

    BEGIN
        INSERT INTO audit.smtp_configuration
            (configuration_id, recipient_email, smtp_host, smtp_port, smtp_username,
             smtp_password_encrypted, use_tls, updated_by_user_id)
        VALUES (2, 'alerts@example.test', 'smtp.example.test', 587, 'fixture', 'fixture-ciphertext', TRUE, account_id);
        RAISE EXCEPTION 'Expected rejection of a second configuration key.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;

    BEGIN
        UPDATE audit.smtp_configuration SET smtp_port = 65536 WHERE configuration_id = 1;
        RAISE EXCEPTION 'Expected invalid port rejection.';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END;
$test$;

ROLLBACK;
