
-- ============================================================
-- Migration 058: User Two-Factor Authentication
-- Vision Reality Multi-Tenant School ERP
-- ============================================================

CREATE TABLE public.user_two_factor_auth (
    two_factor_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    tenant_id UUID
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    authentication_method VARCHAR(20) NOT NULL DEFAULT 'totp',

    encrypted_secret TEXT NOT NULL,

    is_enabled BOOLEAN NOT NULL DEFAULT FALSE,

    is_verified BOOLEAN NOT NULL DEFAULT FALSE,

    enabled_at TIMESTAMPTZ,

    last_verified_at TIMESTAMPTZ,

    reset_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    reset_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    -- Required by Migration 059 composite foreign key.
    CONSTRAINT uq_user_two_factor_auth_id_user
        UNIQUE (two_factor_id, user_id),

    CONSTRAINT chk_two_factor_method
        CHECK (authentication_method IN ('totp')),

    CONSTRAINT chk_two_factor_secret
        CHECK (BTRIM(encrypted_secret) <> ''),

    CONSTRAINT chk_two_factor_enabled
        CHECK (
            is_enabled = FALSE
            OR (
                is_verified = TRUE
                AND enabled_at IS NOT NULL
            )
        ),

    CONSTRAINT chk_two_factor_verification
        CHECK (
            is_verified = FALSE
            OR last_verified_at IS NOT NULL
            OR enabled_at IS NOT NULL
        ),

    CONSTRAINT chk_two_factor_reset
        CHECK (
            (reset_by IS NULL AND reset_at IS NULL)
            OR
            (reset_by IS NOT NULL AND reset_at IS NOT NULL)
        )
);

-- ============================================================
-- One global 2FA record per user
-- One school-level 2FA record per user per school
-- ============================================================

CREATE UNIQUE INDEX uq_user_two_factor_global
    ON public.user_two_factor_auth (user_id)
    WHERE tenant_id IS NULL;

CREATE UNIQUE INDEX uq_user_two_factor_tenant
    ON public.user_two_factor_auth (user_id, tenant_id)
    WHERE tenant_id IS NOT NULL;

-- ============================================================
-- User and School Membership Validation
-- ============================================================

CREATE OR REPLACE FUNCTION public.validate_user_two_factor_auth()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    -- Validate the account.
    PERFORM 1
    FROM public.user_accounts ua
    WHERE ua.user_id = NEW.user_id
      AND ua.account_status = 'active'
      AND ua.is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Two-factor authentication requires an active user account';
    END IF;

    -- Validate school membership for school-level 2FA.
    IF NEW.tenant_id IS NOT NULL THEN

        PERFORM 1
        FROM public.school_memberships sm
        WHERE sm.user_id = NEW.user_id
          AND sm.tenant_id = NEW.tenant_id
          AND sm.membership_status = 'active'
          AND sm.is_deleted = FALSE
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Two-factor user must have an active membership in the selected school';
        END IF;

    END IF;

    -- Validate the administrator resetting 2FA.
    IF NEW.reset_by IS NOT NULL THEN

        PERFORM 1
        FROM public.user_accounts ua
        WHERE ua.user_id = NEW.reset_by
          AND ua.account_status = 'active'
          AND ua.is_deleted = FALSE
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Two-factor reset must be performed by an active user account';
        END IF;

        IF NEW.tenant_id IS NOT NULL THEN

            PERFORM 1
            FROM public.school_memberships sm
            WHERE sm.user_id = NEW.reset_by
              AND sm.tenant_id = NEW.tenant_id
              AND sm.membership_status = 'active'
              AND sm.is_deleted = FALSE
            FOR SHARE;

            IF NOT FOUND THEN
                RAISE EXCEPTION
                    'Resetting user must have an active membership in the same school';
            END IF;

        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_user_two_factor_auth
BEFORE INSERT OR UPDATE OF
    user_id,
    tenant_id,
    reset_by
ON public.user_two_factor_auth
FOR EACH ROW
EXECUTE FUNCTION public.validate_user_two_factor_auth();

-- ============================================================
-- Indexes
-- ============================================================

CREATE INDEX idx_user_two_factor_user
    ON public.user_two_factor_auth (user_id);

CREATE INDEX idx_user_two_factor_tenant
    ON public.user_two_factor_auth (tenant_id)
    WHERE tenant_id IS NOT NULL;

-- ============================================================
-- Updated Timestamp Trigger
-- ============================================================

CREATE TRIGGER trg_user_two_factor_auth_updated_at
BEFORE UPDATE ON public.user_two_factor_auth
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================================
-- Row Level Security
-- ============================================================

ALTER TABLE public.user_two_factor_auth
ENABLE ROW LEVEL SECURITY;

-- RLS policies will be created during the security migration phase.
-- Encrypted TOTP secrets must never be exposed to frontend users.
-- Backend access must be restricted to authorized authentication flows.

-- ============================================================
-- End of Migration 058
-- ============================================================
