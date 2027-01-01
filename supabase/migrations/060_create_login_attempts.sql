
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

-- Validate that a known user belongs to the selected school.
-- Unknown login identifiers are allowed for failed login tracking.

CREATE OR REPLACE FUNCTION validate_login_attempt()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.user_id IS NOT NULL
       AND NEW.tenant_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE user_id = NEW.user_id
             AND tenant_id = NEW.tenant_id
       ) THEN
        RAISE EXCEPTION
            'Login attempt user must belong to the selected school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_login_attempt
BEFORE INSERT OR UPDATE OF user_id, tenant_id
ON login_attempts
FOR EACH ROW
EXECUTE FUNCTION validate_login_attempt();

CREATE INDEX idx_login_attempts_identifier
    ON login_attempts(login_identifier, attempted_at DESC);

CREATE INDEX idx_login_attempts_ip
    ON login_attempts(ip_address, attempted_at DESC);

CREATE INDEX idx_login_attempts_user
    ON login_attempts(user_id, attempted_at DESC);

CREATE INDEX idx_login_attempts_tenant
    ON login_attempts(tenant_id, attempted_at DESC);
