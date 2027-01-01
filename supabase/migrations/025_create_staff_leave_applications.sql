
-- ============================================
-- Migration 025: Staff Leave Applications
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_leave_applications (
    leave_application_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    staff_id UUID NOT NULL
        REFERENCES public.staff(staff_id)
        ON DELETE RESTRICT,

    leave_type_id UUID NOT NULL
        REFERENCES public.staff_leave_types(leave_type_id)
        ON DELETE RESTRICT,

    start_date DATE NOT NULL,
    end_date DATE NOT NULL,

    leave_duration_type VARCHAR(20) NOT NULL DEFAULT 'full_day'
        CHECK (leave_duration_type IN ('full_day', 'half_day')),

    total_leave_days NUMERIC(6,2) NOT NULL,

    reason TEXT NOT NULL,

    -- Store a private Supabase Storage object path,
    -- not a publicly accessible document URL.
    supporting_document_url TEXT,

    application_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (
            application_status IN (
                'pending',
                'approved',
                'rejected',
                'cancelled'
            )
        ),

    reviewed_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    reviewed_at TIMESTAMPTZ,
    reviewer_remarks TEXT,

    cancelled_at TIMESTAMPTZ,
    cancellation_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_staff_leave_application_dates
        CHECK (end_date >= start_date),

    CONSTRAINT chk_staff_leave_application_reason
        CHECK (btrim(reason) <> ''),

    CONSTRAINT chk_staff_leave_application_total_days
        CHECK (
            total_leave_days > 0
            AND total_leave_days <= (end_date - start_date + 1)
        ),

    CONSTRAINT chk_staff_leave_application_duration
        CHECK (
            (
                leave_duration_type = 'half_day'
                AND start_date = end_date
                AND total_leave_days = 0.5
            )
            OR
            (
                leave_duration_type = 'full_day'
                AND total_leave_days = trunc(total_leave_days)
            )
        ),

    CONSTRAINT chk_staff_leave_application_review
        CHECK (
            (
                application_status IN ('approved', 'rejected')
                AND reviewed_by IS NOT NULL
                AND reviewed_at IS NOT NULL
            )
            OR
            (
                application_status IN ('pending', 'cancelled')
                AND reviewed_by IS NULL
                AND reviewed_at IS NULL
            )
        ),

    CONSTRAINT chk_staff_leave_application_cancellation
        CHECK (
            (
                application_status = 'cancelled'
                AND cancelled_at IS NOT NULL
            )
            OR
            (
                application_status <> 'cancelled'
                AND cancelled_at IS NULL
                AND cancellation_reason IS NULL
            )
        ),

    CONSTRAINT chk_staff_leave_applications_deletion_status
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
-- Tenant and Relationship Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_staff_leave_application()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    staff_tenant_id UUID;
    staff_deleted BOOLEAN;
    staff_status_value VARCHAR(30);

    leave_type_tenant_id UUID;
    leave_type_deleted BOOLEAN;
    leave_type_status_value VARCHAR(20);
BEGIN
    -- Validate staff ownership and status.
    SELECT tenant_id, is_deleted, employment_status
    INTO staff_tenant_id, staff_deleted, staff_status_value
    FROM public.staff
    WHERE staff_id = NEW.staff_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Staff record does not exist';
    END IF;

    IF staff_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Staff member belongs to another school';
    END IF;

    IF staff_deleted OR staff_status_value <> 'active' THEN
        RAISE EXCEPTION 'Only active staff can apply for leave';
    END IF;

    -- Validate leave type ownership and status.
    SELECT tenant_id, is_deleted, status
    INTO leave_type_tenant_id,
         leave_type_deleted,
         leave_type_status_value
    FROM public.staff_leave_types
    WHERE leave_type_id = NEW.leave_type_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Leave type does not exist';
    END IF;

    IF leave_type_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Leave type belongs to another school';
    END IF;

    IF leave_type_deleted OR leave_type_status_value <> 'active' THEN
        RAISE EXCEPTION 'Selected leave type is inactive or deleted';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_staff_leave_application
BEFORE INSERT OR UPDATE OF tenant_id, staff_id, leave_type_id
ON public.staff_leave_applications
FOR EACH ROW
EXECUTE FUNCTION public.validate_staff_leave_application();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_staff_leave_applications_tenant
    ON public.staff_leave_applications (tenant_id);

CREATE INDEX idx_staff_leave_applications_staff
    ON public.staff_leave_applications (staff_id);

CREATE INDEX idx_staff_leave_applications_leave_type
    ON public.staff_leave_applications (leave_type_id);

CREATE INDEX idx_staff_leave_applications_dates
    ON public.staff_leave_applications
    (tenant_id, start_date, end_date);

CREATE INDEX idx_staff_leave_applications_status
    ON public.staff_leave_applications
    (tenant_id, application_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_staff_leave_applications_reviewer
    ON public.staff_leave_applications (reviewed_by)
    WHERE reviewed_by IS NOT NULL;

CREATE INDEX idx_staff_leave_applications_deleted
    ON public.staff_leave_applications (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_staff_leave_applications_updated_at
BEFORE UPDATE ON public.staff_leave_applications
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.staff_leave_applications
ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 025
-- ============================================
