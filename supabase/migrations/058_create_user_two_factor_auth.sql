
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

    CONSTRAINT chk_two_factor_enabled
        CHECK (
            is_enabled = FALSE
            OR (
                is_verified = TRUE
                AND enabled_at IS NOT NULL
            )
        ),

    CONSTRAINT chk_two_factor_reset
        CHECK (
            (reset_by IS NULL AND reset_at IS NULL)
            OR
            (reset_by IS NOT NULL AND reset_at IS NOT NULL)
        )
);

-- Enforce one record per user for platform-level authentication,
-- and one record per user per school for school-level authentication.

CREATE UNIQUE INDEX uq_user_two_factor_global
    ON user_two_factor_auth(user_id)
    WHERE tenant_id IS NULL;

CREATE UNIQUE INDEX uq_user_two_factor_tenant
    ON user_two_factor_auth(user_id, tenant_id)
    WHERE tenant_id IS NOT NULL;

CREATE OR REPLACE FUNCTION validate_user_two_factor_auth()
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
            'Two-factor user must belong to the selected school';
    END IF;

    IF NEW.reset_by IS NOT NULL THEN
        IF NEW.tenant_id IS NOT NULL THEN
            IF NOT EXISTS (
                SELECT 1
                FROM school_memberships
                WHERE tenant_id = NEW.tenant_id
                  AND user_id = NEW.reset_by
            ) THEN
                RAISE EXCEPTION
                    'Resetting user must belong to the same school';
            END IF;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_user_two_factor_auth
BEFORE INSERT OR UPDATE OF user_id, tenant_id, reset_by
ON user_two_factor_auth
FOR EACH ROW
EXECUTE FUNCTION validate_user_two_factor_auth();

CREATE INDEX idx_user_two_factor_user
    ON user_two_factor_auth(user_id);

CREATE INDEX idx_user_two_factor_tenant
    ON user_two_factor_auth(tenant_id);
