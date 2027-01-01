CREATE TABLE user_two_factor_auth (
    two_factor_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES user_accounts(user_id),

    tenant_id UUID
        REFERENCES schools(tenant_id),

    authentication_method VARCHAR(20) NOT NULL DEFAULT 'totp'
        CHECK (
            authentication_method IN ('totp')
        ),

    encrypted_secret TEXT NOT NULL,

    is_enabled BOOLEAN NOT NULL DEFAULT FALSE,

    is_verified BOOLEAN NOT NULL DEFAULT FALSE,

    enabled_at TIMESTAMPTZ,

    last_verified_at TIMESTAMPTZ,

    reset_by UUID
        REFERENCES user_accounts(user_id),

    reset_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_user_two_factor
        UNIQUE (user_id, tenant_id),

    CONSTRAINT chk_two_factor_enabled
        CHECK (
            is_enabled = FALSE
            OR (
                is_verified = TRUE
                AND enabled_at IS NOT NULL
            )
        )
);

CREATE INDEX idx_user_two_factor_user
    ON user_two_factor_auth(user_id);

CREATE INDEX idx_user_two_factor_tenant
    ON user_two_factor_auth(tenant_id);