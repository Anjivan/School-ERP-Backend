
CREATE TABLE public.login_attempts (
    login_attempt_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    tenant_id UUID
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    login_identifier VARCHAR(255) NOT NULL,
    ip_address INET,
    user_agent TEXT,

    is_successful BOOLEAN NOT NULL DEFAULT FALSE,
    failure_reason VARCHAR(100),

    attempted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_login_attempt_result
        CHECK (
            (is_successful = TRUE AND user_id IS NOT NULL
                AND failure_reason IS NULL)
            OR
            (is_successful = FALSE)
        )
);

CREATE OR REPLACE FUNCTION public.validate_login_attempt()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_account_status VARCHAR(20);
    v_account_deleted BOOLEAN;
    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
BEGIN
    -- Unknown identifiers are allowed for failed-login tracking.
    IF NEW.user_id IS NULL THEN
        IF NEW.is_successful = TRUE THEN
            RAISE EXCEPTION
                'A successful login attempt must reference a user';
        END IF;

        RETURN NEW;
    END IF;

    SELECT account_status, is_deleted
    INTO v_account_status, v_account_deleted
    FROM public.user_accounts
    WHERE user_id = NEW.user_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Login attempt user does not exist';
    END IF;

    IF NEW.is_successful = TRUE
       AND (
           v_account_status <> 'active'
           OR v_account_deleted = TRUE
       ) THEN
        RAISE EXCEPTION
            'Inactive, suspended or deleted users cannot have successful login attempts';
    END IF;

    -- School-specific login must have an active membership.
    IF NEW.tenant_id IS NOT NULL THEN
        SELECT membership_status, is_deleted
        INTO v_membership_status, v_membership_deleted
        FROM public.school_memberships
        WHERE user_id = NEW.user_id
          AND tenant_id = NEW.tenant_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Login attempt user does not belong to the selected school';
        END IF;

        IF NEW.is_successful = TRUE
           AND (
               v_membership_status <> 'active'
               OR v_membership_deleted = TRUE
           ) THEN
            RAISE EXCEPTION
                'Inactive or deleted school memberships cannot have successful login attempts';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_login_attempt
BEFORE INSERT OR UPDATE OF user_id, tenant_id, is_successful
ON public.login_attempts
FOR EACH ROW
EXECUTE FUNCTION public.validate_login_attempt();

CREATE INDEX idx_login_attempts_identifier
    ON public.login_attempts(login_identifier, attempted_at DESC);

CREATE INDEX idx_login_attempts_ip
    ON public.login_attempts(ip_address, attempted_at DESC);

CREATE INDEX idx_login_attempts_user
    ON public.login_attempts(user_id, attempted_at DESC)
    WHERE user_id IS NOT NULL;

CREATE INDEX idx_login_attempts_tenant
    ON public.login_attempts(tenant_id, attempted_at DESC)
    WHERE tenant_id IS NOT NULL;

ALTER TABLE public.login_attempts
ENABLE ROW LEVEL SECURITY;
