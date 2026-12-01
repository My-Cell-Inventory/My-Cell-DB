ALTER TABLE identity.notice_acceptances
    ADD CONSTRAINT notice_acceptances_registered_user_id_fkey
        FOREIGN KEY (registered_user_id) REFERENCES identity.users (user_id),
    ADD CONSTRAINT notice_acceptances_registered_by_user_id_fkey
        FOREIGN KEY (registered_by_user_id) REFERENCES identity.users (user_id);
