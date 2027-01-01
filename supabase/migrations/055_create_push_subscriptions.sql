
-- ============================================
-- Migration 055: Push Subscriptions
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.push_subscriptions (
    subscription_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    user_id UUID NOT NULL
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    user_role VARCHAR(30) NOT NULL
        CHECK (
            user_role IN (
                'admin',
                'teacher',
                'parent',
                'student'
            )
        ),

    endpoint TEXT NOT NULL,

    p256dh_key TEXT NOT NULL,

    auth_key TEXT NOT NULL,

    device_name VARCHAR(150),

    subscription_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            subscription_status IN (
                'active',
                'expired',
                'disabled'
            )
        ),

    subscribed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    last_used_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_push_endpoint
        CHECK (BTRIM(endpoint) <> ''),

    CONSTRAINT chk_push_p256dh
        CHECK (BTRIM(p256dh_key) <> ''),

    CONSTRAINT chk_push_auth_key
        CHECK (BTRIM(auth_key) <> ''),

    CONSTRAINT chk_push_device_name
        CHECK (
            device_name IS NULL
            OR BTRIM(device_name) <> ''
        ),

    CONSTRAINT chk_push_subscription_deleted
        CHECK (
            (
                is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL
            )
            OR
            (
                is_deleted = TRUE
                AND deleted_at IS NOT NULL
                AND deleted_by IS NOT NULL
            )
        )
);

-- ============================================
-- Membership and Role Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_push_subscription()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_has_role BOOLEAN;
BEGIN
    PERFORM 1
    FROM public.school_memberships sm
    WHERE sm.tenant_id = NEW.tenant_id
      AND sm.user_id = NEW.user_id
      AND sm.membership_status = 'active'
      AND sm.is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Push subscription user must have an active school membership';
    END IF;

    -- Verify that the user has the selected role in this school.
    SELECT EXISTS (
        SELECT 1
        FROM public.user_role_assignments ura
        JOIN public.roles r
          ON r.role_id = ura.role_id
        JOIN public.school_memberships sm
          ON sm.membership_id = ura.membership_id
        WHERE sm.tenant_id = NEW.tenant_id
          AND sm.user_id = NEW.user_id
          AND sm.membership_status = 'active'
          AND sm.is_deleted = FALSE
          AND ura.tenant_id = NEW.tenant_id
          AND ura.is_deleted = FALSE
          AND r.is_deleted = FALSE
          AND LOWER(r.role_code) = LOWER(NEW.user_role)
    )
    INTO v_has_role;

    IF NOT v_has_role THEN
        RAISE EXCEPTION
            'Selected push subscription role is not assigned to this user';
    END IF;

    IF NEW.deleted_by IS NOT NULL THEN

        PERFORM 1
        FROM public.school_memberships sm
        WHERE sm.tenant_id = NEW.tenant_id
          AND sm.user_id = NEW.deleted_by
          AND sm.membership_status = 'active'
          AND sm.is_deleted = FALSE
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Push subscription deleter must have an active school membership';
        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_push_subscription
BEFORE INSERT OR UPDATE OF
    tenant_id,
    user_id,
    user_role,
    deleted_by
ON public.push_subscriptions
FOR EACH ROW
EXECUTE FUNCTION public.validate_push_subscription();

-- ============================================
-- Unique Active Endpoint
-- ============================================

CREATE UNIQUE INDEX uq_push_subscription_active_endpoint
    ON public.push_subscriptions (tenant_id, endpoint)
    WHERE is_deleted = FALSE;

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_push_subscriptions_tenant
    ON public.push_subscriptions (tenant_id);

CREATE INDEX idx_push_subscriptions_user
    ON public.push_subscriptions (user_id);

CREATE INDEX idx_push_subscriptions_active
    ON public.push_subscriptions (tenant_id, user_id)
    WHERE subscription_status = 'active'
      AND is_deleted = FALSE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_push_subscriptions_updated_at
BEFORE UPDATE ON public.push_subscriptions
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.push_subscriptions ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 055
-- ============================================
