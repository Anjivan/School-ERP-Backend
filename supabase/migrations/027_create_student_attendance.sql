
-- ============================================
-- Migration 027: Student Attendance
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.student_attendance (
    attendance_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    student_id UUID NOT NULL
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

    enrollment_id UUID NOT NULL
        REFERENCES public.student_enrollments(enrollment_id)
        ON DELETE RESTRICT,

    attendance_date DATE NOT NULL,

    attendance_status VARCHAR(20) NOT NULL
        CHECK (
            attendance_status IN ('present', 'absent')
        ),

    remarks TEXT,

    recorded_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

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

    CONSTRAINT uq_student_attendance_date
        UNIQUE (tenant_id, student_id, attendance_date),

    CONSTRAINT chk_student_attendance_deletion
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
-- Tenant and Enrollment Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_student_attendance()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant UUID;
    v_student UUID;
    v_deleted BOOLEAN;
    v_status VARCHAR(30);
BEGIN
    -- Validate student belongs to this tenant.
    PERFORM 1
    FROM public.students
    WHERE student_id = NEW.student_id
      AND tenant_id = NEW.tenant_id
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid or deleted student for this school';
    END IF;

    -- Validate enrollment belongs to the student and tenant.
    SELECT tenant_id, student_id, is_deleted, enrollment_status
    INTO v_tenant, v_student, v_deleted, v_status
    FROM public.student_enrollments
    WHERE enrollment_id = NEW.enrollment_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student enrollment does not exist';
    END IF;

    IF v_tenant <> NEW.tenant_id
       OR v_student <> NEW.student_id THEN
        RAISE EXCEPTION 'Enrollment does not match the student and school';
    END IF;

    IF v_deleted OR v_status NOT IN ('active', 'promoted') THEN
        RAISE EXCEPTION 'Attendance cannot be recorded for this enrollment';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_student_attendance
BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_id,
    enrollment_id
ON public.student_attendance
FOR EACH ROW
EXECUTE FUNCTION public.validate_student_attendance();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_student_attendance_tenant
    ON public.student_attendance (tenant_id);

CREATE INDEX idx_student_attendance_student
    ON public.student_attendance (student_id);

CREATE INDEX idx_student_attendance_enrollment
    ON public.student_attendance (enrollment_id);

CREATE INDEX idx_student_attendance_date
    ON public.student_attendance (tenant_id, attendance_date);

CREATE INDEX idx_student_attendance_status
    ON public.student_attendance
    (tenant_id, attendance_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_student_attendance_deleted
    ON public.student_attendance (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_student_attendance_updated_at
BEFORE UPDATE ON public.student_attendance
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.student_attendance
ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 027
-- ============================================
