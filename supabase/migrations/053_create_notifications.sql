
-- ============================================
-- Migration 053: Notifications
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.notifications (
    notification_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    notification_title VARCHAR(200) NOT NULL,

    notification_message TEXT NOT NULL,

    notification_type VARCHAR(50) NOT NULL
        CHECK (
            notification_type IN (
                'notice',
                'homework',
                'examination_result',
                'fee_reminder',
                'timetable_change',
                'attendance',
                'general',
                'system'
            )
        ),

    target_role VARCHAR(30)
        CHECK (
            target_role IS NULL
            OR target_role IN (
                'admin',
                'teacher',
                'parent',
                'student',
                'all'
            )
        ),

    reference_type VARCHAR(50),

    reference_id UUID,

    notification_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            notification_status IN ('active', 'cancelled')
        ),

    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_notifications_tenant_notification
        UNIQUE (tenant_id, notification_id),

    CONSTRAINT chk_notification_title
        CHECK (BTRIM(notification_title) <> ''),

    CONSTRAINT chk_notification_message
        CHECK (BTRIM(notification_message) <> ''),

    CONSTRAINT chk_notification_reference
        CHECK (
            (
                reference_type IS NULL
                AND reference_id IS NULL
            )
            OR
            (
                reference_type IS NOT NULL
                AND BTRIM(reference_type) <> ''
                AND reference_id IS NOT NULL
            )
        ),

    CONSTRAINT chk_notification_deletion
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
-- Creator Membership Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_notification_membership()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.created_by IS NOT NULL THEN

        PERFORM 1
        FROM public.school_memberships sm
        WHERE sm.user_id = NEW.created_by
          AND sm.tenant_id = NEW.tenant_id
          AND sm.membership_status = 'active'
          AND sm.is_deleted = FALSE
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Notification creator must have an active membership in this school';
        END IF;

    END IF;

    IF NEW.updated_by IS NOT NULL THEN

        PERFORM 1
        FROM public.school_memberships sm
        WHERE sm.user_id = NEW.updated_by
          AND sm.tenant_id = NEW.tenant_id
          AND sm.membership_status = 'active'
          AND sm.is_deleted = FALSE
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Notification updater must have an active membership in this school';
        END IF;

    END IF;

    IF NEW.deleted_by IS NOT NULL THEN

        PERFORM 1
        FROM public.school_memberships sm
        WHERE sm.user_id = NEW.deleted_by
          AND sm.tenant_id = NEW.tenant_id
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

CREATE TRIGGER trg_validate_notification_membership
BEFORE INSERT OR UPDATE OF
    tenant_id,
    created_by,
    updated_by,
    deleted_by
ON public.notifications
FOR EACH ROW
EXECUTE FUNCTION public.validate_notification_membership();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_notifications_tenant
    ON public.notifications (tenant_id);

CREATE INDEX idx_notifications_type
    ON public.notifications (tenant_id, notification_type);

CREATE INDEX idx_notifications_created_at
    ON public.notifications (tenant_id, created_at DESC);

CREATE INDEX idx_notifications_status
    ON public.notifications (tenant_id, notification_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_notifications_reference
    ON public.notifications (tenant_id, reference_type, reference_id)
    WHERE reference_id IS NOT NULL;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_notifications_updated_at
BEFORE UPDATE ON public.notifications
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 053
-- ============================================
