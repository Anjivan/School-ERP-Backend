CREATE TABLE user_sessions (
    session_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES user_accounts(user_id),

    tenant_id UUID
        REFERENCES schools(tenant_id),

    auth_session_id UUID,

    device_name VARCHAR(150),

    ip_address INET,

    user_agent TEXT,

    session_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            session_status IN (
                'active',
                'expired',
                'revoked'
            )
        ),

    last_activity_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    expires_at TIMESTAMPTZ NOT NULL,

    revoked_at TIMESTAMPTZ,

    revoked_by UUID
        REFERENCES user_accounts(user_id),

    revocation_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_user_session_expiry
        CHECK (expires_at > created_at),

    CONSTRAINT chk_user_session_revocation
        CHECK (
            (session_status = 'revoked' AND revoked_at IS NOT NULL)
            OR
            (session_status <> 'revoked' AND revoked_at IS NULL)
        )
);

CREATE INDEX idx_user_sessions_user
    ON user_sessions(user_id);

CREATE INDEX idx_user_sessions_tenant
    ON user_sessions(tenant_id);

CREATE INDEX idx_user_sessions_active
    ON user_sessions(user_id, session_status)
    WHERE session_status = 'active';

CREATE INDEX idx_user_sessions_expiry
    ON user_sessions(expires_at);