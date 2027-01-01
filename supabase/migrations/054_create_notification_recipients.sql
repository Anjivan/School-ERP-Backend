
-- ============================================
-- Migration 054: Notification Recipients
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.notification_recipients (
    recipient_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    notification_id UUID NOT NULL,

    user_id UUID NOT NULL
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    delivery_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (
            delivery_status IN ('pending', 'delivered', 'failed')
        ),

    is_read BOOLEAN NOT NULL DEFAULT FALSE,

    read_at TIMESTAMPTZ,

    delivered_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_notification_recipient
        UNIQUE (notification_id, user_id),

    CONSTRAINT uq_notification_recipient_tenant
        UNIQUE (tenant_id, recipient_id),

    CONSTRAINT fk_notification_recipient_notification
        FOREIGN KEY (tenant_id, notification_id)
        REFERENCES public.notifications(tenant_id, notification_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_notification_read_status
        CHECK (
            (
                is_read = FALSE
                AND read_at IS NULL
            )
            OR
            (
                is_read = TRUE
                AND read_at IS NOT NULL
            )
        ),

    CONSTRAINT chk_notification_delivery_status
        CHECK (
            (
                delivery_status <> 'delivered'
                AND delivered_at IS NULL
            )
            OR
            (
                delivery_status = 'delivered'
                AND delivered_at IS NOT NULL
            )
        ),

    CONSTRAINT chk_notification_deleted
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
-- Recipient Membership Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_notification_recipient()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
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
            'Notification recipient must have an active membership in this school';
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
                'Notification deleter must have an active membership in this school';
        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_notification_recipient
BEFORE INSERT OR UPDATE OF
    tenant_id,
    notification_id,
    user_id,
    deleted_by
ON public.notification_recipients
FOR EACH ROW
EXECUTE FUNCTION public.validate_notification_recipient();

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_notification_recipients_updated_at
BEFORE UPDATE ON public.notification_recipients
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_notification_recipients_tenant
    ON public.notification_recipients (tenant_id);

CREATE INDEX idx_notification_recipients_user
    ON public.notification_recipients (user_id);

CREATE INDEX idx_notification_recipients_unread
    ON public.notification_recipients (tenant_id, user_id, created_at DESC)
    WHERE is_read = FALSE
      AND is_deleted = FALSE;

CREATE INDEX idx_notification_recipients_notification
    ON public.notification_recipients (tenant_id, notification_id);

CREATE INDEX idx_notification_recipients_delivery
    ON public.notification_recipients (tenant_id, delivery_status)
    WHERE is_deleted = FALSE;

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.notification_recipients ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 054
-- ============================================
