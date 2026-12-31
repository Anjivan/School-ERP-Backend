
-- ============================================
-- Migration 027: Create Student Attendance
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.student_attendance (

    -- Primary identification
    attendance_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_student_attendance_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Student relationship
    student_id UUID NOT NULL,

    CONSTRAINT fk_student_attendance_student
        FOREIGN KEY (student_id)
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

    -- Enrollment relationship
    enrollment_id UUID NOT NULL,

    CONSTRAINT fk_student_attendance_enrollment
        FOREIGN KEY (enrollment_id)
        REFERENCES public.student_enrollments(enrollment_id)
        ON DELETE RESTRICT,

    -- Attendance date
    attendance_date DATE NOT NULL,

    -- Attendance status
    attendance_status VARCHAR(20) NOT NULL
        CHECK (
            attendance_status IN (
                'present',
                'absent',
                'late',
                'half_day',
                'on_leave'
            )
        ),

    -- Attendance time
    check_in_time TIMESTAMPTZ,

    -- Remarks
    remarks TEXT,

    -- Person recording attendance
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

    -- One attendance record per student per date
    CONSTRAINT uq_student_attendance_date
        UNIQUE (
            tenant_id,
            student_id,
            attendance_date
        ),

    -- Check-in time consistency
    CONSTRAINT chk_student_attendance_check_in
        CHECK (
            attendance_status IN ('present', 'late', 'half_day')
            OR check_in_time IS NULL
        ),

    -- Deletion consistency
    CONSTRAINT chk_student_attendance_deletion_status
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
-- Tenant and Enrollment Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_student_attendance()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    enrollment_tenant_id UUID;
    enrollment_student_id UUID;
    enrollment_deleted BOOLEAN;
    enrollment_status_value VARCHAR(30);
BEGIN

    SELECT
        tenant_id,
        student_id,
        is_deleted,
        enrollment_status
    INTO
        enrollment_tenant_id,
        enrollment_student_id,
        enrollment_deleted,
        enrollment_status_value
    FROM public.student_enrollments
    WHERE enrollment_id = NEW.enrollment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student enrollment does not exist';
    END IF;

    IF enrollment_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Enrollment belongs to another school';
    END IF;

    IF enrollment_student_id <> NEW.student_id THEN
        RAISE EXCEPTION 'Enrollment does not belong to this student';
    END IF;

    IF enrollment_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot record attendance for a deleted enrollment';
    END IF;

    IF enrollment_status_value NOT IN (
        'active',
        'promoted'
    ) THEN
        RAISE EXCEPTION 'Attendance cannot be recorded for this enrollment status';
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

CREATE INDEX idx_student_attendance_tenant_id
ON public.student_attendance (tenant_id);

CREATE INDEX idx_student_attendance_student_id
ON public.student_attendance (student_id);

CREATE INDEX idx_student_attendance_enrollment_id
ON public.student_attendance (enrollment_id);

CREATE INDEX idx_student_attendance_date
ON public.student_attendance (tenant_id, attendance_date);

CREATE INDEX idx_student_attendance_status
ON public.student_attendance (tenant_id, attendance_status);

CREATE INDEX idx_student_attendance_deleted
ON public.student_attendance (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 027
-- ============================================
