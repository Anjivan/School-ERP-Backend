CREATE TABLE login_attempts (
    login_attempt_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID
        REFERENCES user_accounts(user_id),

    tenant_id UUID
        REFERENCES schools(tenant_id),

    login_identifier VARCHAR(255) NOT NULL,

    ip_address INET,

    user_agent TEXT,

    is_successful BOOLEAN NOT NULL DEFAULT FALSE,

    failure_reason VARCHAR(100),

    attempted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_login_attempt_result
        CHECK (
            (is_successful = TRUE AND failure_reason IS NULL)
            OR
            (is_successful = FALSE)
        )
);

CREATE INDEX idx_login_attempts_identifier
    ON login_attempts(login_identifier, attempted_at DESC);

CREATE INDEX idx_login_attempts_ip
    ON login_attempts(ip_address, attempted_at DESC);

CREATE INDEX idx_login_attempts_user
    ON login_attempts(user_id, attempted_at DESC);

CREATE INDEX idx_login_attempts_tenant
    ON login_attempts(tenant_id, attempted_at DESC);