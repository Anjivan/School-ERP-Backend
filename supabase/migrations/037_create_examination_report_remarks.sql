
-- ============================================
-- Migration 037: Examination Report Remarks
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examination_report_remarks (
    report_remark_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    examination_id UUID NOT NULL
        REFERENCES public.examinations(examination_id)
        ON DELETE RESTRICT,

    student_id UUID NOT NULL
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

    enrollment_id UUID NOT NULL
        REFERENCES public.student_enrollments(enrollment_id)
        ON DELETE RESTRICT,

    teacher_remarks TEXT,
    principal_remarks TEXT,
    attendance_remarks TEXT,

    entered_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_examination_student_remarks
        UNIQUE (examination_id, student_id),

    CONSTRAINT chk_examination_report_remark_deletion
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
-- Validate Report Remark Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_examination_report_remark()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_exam_tenant UUID;
    v_exam_year UUID;
    v_exam_deleted BOOLEAN;

    v_exam_class UUID;
    v_exam_section UUID;
    v_exam_class_section_id UUID;

    v_class_section_tenant UUID;
    v_class_section_deleted BOOLEAN;
    v_participation_status VARCHAR(20);

    v_student_tenant UUID;
    v_student_deleted BOOLEAN;

    v_enrollment_tenant UUID;
    v_enrollment_student UUID;
    v_enrollment_class UUID;
    v_enrollment_section UUID;
    v_enrollment_year UUID;
    v_enrollment_deleted BOOLEAN;
BEGIN
    -- Validate examination.
    SELECT tenant_id, academic_year_id, is_deleted
    INTO v_exam_tenant, v_exam_year, v_exam_deleted
    FROM public.examinations
    WHERE examination_id = NEW.examination_id
    FOR SHARE;

    IF NOT FOUND
        OR v_exam_tenant <> NEW.tenant_id
        OR v_exam_deleted THEN
        RAISE EXCEPTION 'Invalid examination';
    END IF;

    -- Validate student.
    SELECT tenant_id, is_deleted
    INTO v_student_tenant, v_student_deleted
    FROM public.students
    WHERE student_id = NEW.student_id
    FOR SHARE;

    IF NOT FOUND
        OR v_student_tenant <> NEW.tenant_id
        OR v_student_deleted THEN
        RAISE EXCEPTION 'Invalid student';
    END IF;

    -- Validate enrollment.
    SELECT
        tenant_id,
        student_id,
        class_id,
        section_id,
        academic_year_id,
        is_deleted
    INTO
        v_enrollment_tenant,
        v_enrollment_student,
        v_enrollment_class,
        v_enrollment_section,
        v_enrollment_year,
        v_enrollment_deleted
    FROM public.student_enrollments
    WHERE enrollment_id = NEW.enrollment_id
    FOR SHARE;

    IF NOT FOUND
        OR v_enrollment_tenant <> NEW.tenant_id
        OR v_enrollment_deleted THEN
        RAISE EXCEPTION 'Invalid student enrollment';
    END IF;

    IF v_enrollment_student <> NEW.student_id THEN
        RAISE EXCEPTION
            'Enrollment does not belong to the selected student';
    END IF;

    IF v_enrollment_year <> v_exam_year THEN
        RAISE EXCEPTION
            'Student enrollment does not match the examination academic year';
    END IF;

    -- Find the student's examination class-section.
    SELECT
        ecs.examination_class_section_id,
        ecs.class_id,
        ecs.section_id
    INTO
        v_exam_class_section_id,
        v_exam_class,
        v_exam_section
    FROM public.examination_class_sections ecs
    WHERE ecs.examination_id = NEW.examination_id
      AND ecs.tenant_id = NEW.tenant_id
      AND ecs.is_deleted = FALSE
      AND ecs.participation_status = 'active'
      AND ecs.class_id = v_enrollment_class
      AND ecs.section_id = v_enrollment_section
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Student enrollment does not belong to a participating examination class-section';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_examination_report_remark
BEFORE INSERT OR UPDATE OF
    tenant_id,
    examination_id,
    student_id,
    enrollment_id
ON public.examination_report_remarks
FOR EACH ROW
EXECUTE FUNCTION public.validate_examination_report_remark();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_examination_report_remarks_tenant
    ON public.examination_report_remarks (tenant_id);

CREATE INDEX idx_examination_report_remarks_exam
    ON public.examination_report_remarks (examination_id);

CREATE INDEX idx_examination_report_remarks_student
    ON public.examination_report_remarks (student_id);

CREATE INDEX idx_examination_report_remarks_enrollment
    ON public.examination_report_remarks (enrollment_id);

CREATE INDEX idx_examination_report_remarks_deleted
    ON public.examination_report_remarks (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_examination_report_remarks_updated_at
BEFORE UPDATE ON public.examination_report_remarks
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.examination_report_remarks ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 037
-- ============================================
