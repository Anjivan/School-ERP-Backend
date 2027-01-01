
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

-- Validate tenant membership and revoking user.
-- NULL tenant_id is allowed for platform-level sessions.

CREATE OR REPLACE FUNCTION validate_user_session()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.tenant_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE tenant_id = NEW.tenant_id
             AND user_id = NEW.user_id
       ) THEN
        RAISE EXCEPTION
            'Session user must belong to the selected school';
    END IF;

    IF NEW.revoked_by IS NOT NULL THEN

        IF NEW.tenant_id IS NOT NULL THEN
            IF NOT EXISTS (
                SELECT 1
                FROM school_memberships
                WHERE tenant_id = NEW.tenant_id
                  AND user_id = NEW.revoked_by
            ) THEN
                RAISE EXCEPTION
                    'Revoking user must belong to the same school';
            END IF;
        ELSE
            IF NOT EXISTS (
                SELECT 1
                FROM user_accounts
                WHERE user_id = NEW.revoked_by
            ) THEN
                RAISE EXCEPTION
                    'Revoking user does not exist';
            END IF;
        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_user_session
BEFORE INSERT OR UPDATE OF user_id, tenant_id, revoked_by
ON user_sessions
FOR EACH ROW
EXECUTE FUNCTION validate_user_session();

CREATE INDEX idx_user_sessions_user
    ON user_sessions(user_id);

CREATE INDEX idx_user_sessions_tenant
    ON user_sessions(tenant_id);

CREATE INDEX idx_user_sessions_active
    ON user_sessions(user_id, session_status)
    WHERE session_status = 'active';

CREATE INDEX idx_user_sessions_expiry
    ON user_sessions(expires_at);
