CREATE TABLE two_factor_backup_codes (
    backup_code_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    two_factor_id UUID NOT NULL
        REFERENCES user_two_factor_auth(two_factor_id),

    user_id UUID NOT NULL
        REFERENCES user_accounts(user_id),

    code_hash TEXT NOT NULL,

    is_used BOOLEAN NOT NULL DEFAULT FALSE,

    used_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_two_factor_backup_code
        UNIQUE (two_factor_id, code_hash),

    CONSTRAINT chk_backup_code_usage
        CHECK (
            (is_used = FALSE AND used_at IS NULL)
            OR
            (is_used = TRUE AND used_at IS NOT NULL)
        )
);

CREATE INDEX idx_backup_codes_user
    ON two_factor_backup_codes(user_id);

CREATE INDEX idx_backup_codes_two_factor
    ON two_factor_backup_codes(two_factor_id);