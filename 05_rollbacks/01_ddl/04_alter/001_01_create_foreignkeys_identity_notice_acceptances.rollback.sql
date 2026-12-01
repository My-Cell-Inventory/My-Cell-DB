ALTER TABLE identity.notice_acceptances
    DROP CONSTRAINT notice_acceptances_registered_by_user_id_fkey,
    DROP CONSTRAINT notice_acceptances_registered_user_id_fkey;
