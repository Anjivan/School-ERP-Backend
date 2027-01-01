
-- ============================================
-- Migration 023: Staff Attendance
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_attendance (
    attendance_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    staff_id UUID NOT NULL
        REFERENCES public.staff(staff_id)
        ON DELETE RESTRICT,

    attendance_date DATE NOT NULL,

    attendance_status VARCHAR(30) NOT NULL
        CHECK (
            attendance_status IN (
                'present',
                'absent',
                'half_day',
                'late',
                'on_leave',
                'weekly_off',
                'holiday'
            )
        ),

    check_in_time TIMESTAMPTZ,
    check_out_time TIMESTAMPTZ,

    remarks TEXT,

    recorded_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- Audit information
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_staff_attendance_staff_date
        UNIQUE (tenant_id, staff_id, attendance_date),

    CONSTRAINT chk_staff_attendance_check_times
        CHECK (
            check_out_time IS NULL
            OR check_in_time IS NULL
            OR check_out_time >= check_in_time
        ),

    CONSTRAINT chk_staff_attendance_deletion_status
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
-- Staff and Tenant Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_staff_attendance()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_staff_tenant_id UUID;
    v_staff_deleted BOOLEAN;
    v_staff_status VARCHAR(30);
BEGIN
    SELECT tenant_id, is_deleted, employment_status
    INTO v_staff_tenant_id, v_staff_deleted, v_staff_status
    FROM public.staff
    WHERE staff_id = NEW.staff_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Staff record does not exist';
    END IF;

    IF v_staff_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Staff member belongs to another school';
    END IF;

    IF v_staff_deleted OR v_staff_status <> 'active' THEN
        RAISE EXCEPTION
            'Attendance cannot be recorded for inactive or deleted staff';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_staff_attendance
BEFORE INSERT OR UPDATE OF tenant_id, staff_id
ON public.staff_attendance
FOR EACH ROW
EXECUTE FUNCTION public.validate_staff_attendance();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_staff_attendance_tenant
    ON public.staff_attendance (tenant_id);

CREATE INDEX idx_staff_attendance_staff
    ON public.staff_attendance (staff_id);

CREATE INDEX idx_staff_attendance_date
    ON public.staff_attendance (tenant_id, attendance_date);

CREATE INDEX idx_staff_attendance_status
    ON public.staff_attendance (tenant_id, attendance_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_staff_attendance_deleted
    ON public.staff_attendance (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_staff_attendance_updated_at
BEFORE UPDATE ON public.staff_attendance
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.staff_attendance ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 023
-- ============================================
