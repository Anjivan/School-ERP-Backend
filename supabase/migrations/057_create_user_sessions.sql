
-- ============================================
-- Migration 057: User Sessions
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.user_sessions (
    session_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- NULL tenant_id represents a platform session.
    tenant_id UUID
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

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
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    revocation_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_user_sessions_auth_session
        UNIQUE (auth_session_id),

    CONSTRAINT chk_user_session_expiry
        CHECK (expires_at > created_at),

    CONSTRAINT chk_user_session_device
        CHECK (
            device_name IS NULL
            OR BTRIM(device_name) <> ''
        ),

    CONSTRAINT chk_user_session_revocation
        CHECK (
            (
                session_status = 'revoked'
                AND revoked_at IS NOT NULL
            )
            OR
            (
                session_status <> 'revoked'
                AND revoked_at IS NULL
                AND revoked_by IS NULL
                AND revocation_reason IS NULL
            )
        ),

    CONSTRAINT chk_user_session_revocation_reason
        CHECK (
            revocation_reason IS NULL
            OR BTRIM(revocation_reason) <> ''
        )
);

-- ============================================
-- Session Membership Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_user_session()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    -- School session: user must have an active
    -- membership in the selected school.
    IF NEW.tenant_id IS NOT NULL THEN

        PERFORM 1
        FROM public.school_memberships sm
        WHERE sm.tenant_id = NEW.tenant_id
          AND sm.user_id = NEW.user_id
          AND sm.membership_status = 'active'
          AND sm.is_deleted = FALSE
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Session user must have an active membership in the selected school';
        END IF;

    END IF;

    -- Validate revoking actor.
    IF NEW.revoked_by IS NOT NULL THEN

        IF NEW.tenant_id IS NOT NULL THEN

            PERFORM 1
            FROM public.school_memberships sm
            WHERE sm.tenant_id = NEW.tenant_id
              AND sm.user_id = NEW.revoked_by
              AND sm.membership_status = 'active'
              AND sm.is_deleted = FALSE
            FOR SHARE;

            IF NOT FOUND THEN
                RAISE EXCEPTION
                    'Revoking user must have an active membership in the same school';
            END IF;

        ELSE

            PERFORM 1
            FROM public.user_accounts ua
            WHERE ua.user_id = NEW.revoked_by
              AND ua.is_deleted = FALSE;

            IF NOT FOUND THEN
                RAISE EXCEPTION
                    'Platform revoking user account does not exist or is deleted';
            END IF;

        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_user_session
BEFORE INSERT OR UPDATE OF
    user_id,
    tenant_id,
    revoked_by
ON public.user_sessions
FOR EACH ROW
EXECUTE FUNCTION public.validate_user_session();

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_user_sessions_updated_at
BEFORE UPDATE ON public.user_sessions
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_user_sessions_user
    ON public.user_sessions (user_id);

CREATE INDEX idx_user_sessions_tenant
    ON public.user_sessions (tenant_id);

CREATE INDEX idx_user_sessions_active
    ON public.user_sessions (user_id, session_status)
    WHERE session_status = 'active';

CREATE INDEX idx_user_sessions_tenant_active
    ON public.user_sessions (tenant_id, user_id)
    WHERE session_status = 'active';

CREATE INDEX idx_user_sessions_expiry
    ON public.user_sessions (expires_at)
    WHERE session_status = 'active';

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.user_sessions ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.
-- Session revocation and platform-wide session management
-- must be restricted to authorized actors.

-- ============================================
-- End of Migration 057
-- ============================================
