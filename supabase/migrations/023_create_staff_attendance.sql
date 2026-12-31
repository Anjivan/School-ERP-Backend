
-- ============================================
-- Migration 023: Create Staff Attendance Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_attendance (

    -- Primary identification
    attendance_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_staff_attendance_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Staff relationship
    staff_id UUID NOT NULL,

    CONSTRAINT fk_staff_attendance_staff
        FOREIGN KEY (staff_id)
        REFERENCES public.staff(staff_id)
        ON DELETE RESTRICT,

    -- Attendance date
    attendance_date DATE NOT NULL,

    -- Attendance status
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

    -- Check-in and check-out
    check_in_time TIMESTAMPTZ,
    check_out_time TIMESTAMPTZ,

    -- Attendance remarks
    remarks TEXT,

    -- Attendance recording information
    recorded_by UUID,

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- One attendance record per staff member per day
    CONSTRAINT uq_staff_attendance_staff_date
        UNIQUE (tenant_id, staff_id, attendance_date),

    -- Check-out must not be earlier than check-in
    CONSTRAINT chk_staff_attendance_check_times
        CHECK (
            check_out_time IS NULL
            OR check_in_time IS NULL
            OR check_out_time >= check_in_time
        ),

    -- Deletion consistency
    CONSTRAINT chk_staff_attendance_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- ============================================
-- Tenant and Staff Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_staff_attendance()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    staff_tenant_id UUID;
    staff_deleted BOOLEAN;
BEGIN

    SELECT tenant_id, is_deleted
    INTO staff_tenant_id, staff_deleted
    FROM public.staff
    WHERE staff_id = NEW.staff_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Staff record does not exist';
    END IF;

    IF staff_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Staff member belongs to another school';
    END IF;

    IF staff_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot record attendance for deleted staff';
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

CREATE INDEX idx_staff_attendance_tenant_id
ON public.staff_attendance (tenant_id);

CREATE INDEX idx_staff_attendance_staff_id
ON public.staff_attendance (staff_id);

CREATE INDEX idx_staff_attendance_date
ON public.staff_attendance (tenant_id, attendance_date);

CREATE INDEX idx_staff_attendance_status
ON public.staff_attendance (tenant_id, attendance_status);

CREATE INDEX idx_staff_attendance_deleted
ON public.staff_attendance (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 023
-- ============================================
