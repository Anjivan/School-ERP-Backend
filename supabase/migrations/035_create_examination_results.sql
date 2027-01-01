-- ============================================
-- Migration 035: Examination Results
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examination_results (
    examination_result_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    examination_subject_id UUID NOT NULL
        REFERENCES public.examination_subjects(examination_subject_id)
        ON DELETE RESTRICT,

    student_id UUID NOT NULL
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

    enrollment_id UUID NOT NULL
        REFERENCES public.student_enrollments(enrollment_id)
        ON DELETE RESTRICT,

    marks_obtained NUMERIC(7,2),

    result_status VARCHAR(20) NOT NULL DEFAULT 'present'
        CHECK (
            result_status IN ('present', 'absent', 'exempted')
        ),

    remarks TEXT,

    entered_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    entered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_examination_result_student
        UNIQUE (examination_subject_id, student_id),

    CONSTRAINT chk_examination_result_marks
        CHECK (
            marks_obtained IS NULL
            OR marks_obtained >= 0
        ),

    CONSTRAINT chk_examination_result_status_marks
        CHECK (
            (
                result_status = 'present'
                AND marks_obtained IS NOT NULL
            )
            OR
            (
                result_status IN ('absent', 'exempted')
                AND marks_obtained IS NULL
            )
        ),

    CONSTRAINT chk_examination_result_deletion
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
-- Validate Examination Result Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_examination_result()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_participation_status TEXT;
    v_tenant UUID;
    v_exam_class_section_id UUID;
    v_maximum_marks NUMERIC(7,2);
    v_deleted BOOLEAN;

    v_exam_class UUID;
    v_exam_section UUID;
    v_exam_id UUID;
    v_exam_year UUID;
    v_exam_tenant UUID;
    v_exam_deleted BOOLEAN;

    v_student_tenant UUID;
    v_student_deleted BOOLEAN;

    v_enrollment_tenant UUID;
    v_enrollment_student UUID;
    v_enrollment_class UUID;
    v_enrollment_section UUID;
    v_enrollment_year UUID;
    v_enrollment_deleted BOOLEAN;
BEGIN
    -- Validate examination subject.
    SELECT
        tenant_id,
        examination_class_section_id,
        maximum_marks,
        is_deleted
    INTO
        v_tenant,
        v_exam_class_section_id,
        v_maximum_marks,
        v_deleted
    FROM public.examination_subjects
    WHERE examination_subject_id = NEW.examination_subject_id
    FOR SHARE;

    IF NOT FOUND
        OR v_tenant <> NEW.tenant_id
        OR v_deleted THEN
        RAISE EXCEPTION 'Invalid examination subject';
    END IF;

    -- Validate examination class-section.
    SELECT
        tenant_id,
        class_id,
        section_id,
        examination_id,
        is_deleted,
        participation_status
    INTO
        v_tenant,
        v_exam_class,
        v_exam_section,
        v_exam_id,
        v_deleted,
        v_participation_status
    FROM public.examination_class_sections
    WHERE examination_class_section_id = v_exam_class_section_id
    FOR SHARE;

    IF NOT FOUND
        OR v_tenant <> NEW.tenant_id
        OR v_deleted
        OR v_participation_status <> 'active' THEN
        RAISE EXCEPTION 'Invalid examination class-section';
    END IF;

    -- Validate examination and retrieve academic year.
    SELECT
        tenant_id,
        academic_year_id,
        is_deleted
    INTO
        v_exam_tenant,
        v_exam_year,
        v_exam_deleted
    FROM public.examinations
    WHERE examination_id = v_exam_id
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

    -- Ensure enrollment belongs to the selected student.
    IF v_enrollment_student <> NEW.student_id THEN
        RAISE EXCEPTION
            'Enrollment does not belong to the selected student';
    END IF;

    -- Ensure enrollment matches examination class, section and year.
    IF v_enrollment_class <> v_exam_class
        OR v_enrollment_section <> v_exam_section
        OR v_enrollment_year <> v_exam_year THEN
        RAISE EXCEPTION
            'Student enrollment does not match the examination class, section and academic year';
    END IF;

    -- Validate marks against maximum marks.
    IF NEW.marks_obtained IS NOT NULL
        AND NEW.marks_obtained > v_maximum_marks THEN
        RAISE EXCEPTION
            'Marks obtained cannot exceed maximum marks (%)',
            v_maximum_marks;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_examination_result
BEFORE INSERT OR UPDATE OF
    tenant_id,
    examination_subject_id,
    student_id,
    enrollment_id,
    marks_obtained,
    result_status
ON public.examination_results
FOR EACH ROW
EXECUTE FUNCTION public.validate_examination_result();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_examination_results_tenant
    ON public.examination_results (tenant_id);

CREATE INDEX idx_examination_results_subject
    ON public.examination_results (examination_subject_id);

CREATE INDEX idx_examination_results_student
    ON public.examination_results (student_id);

CREATE INDEX idx_examination_results_enrollment
    ON public.examination_results (enrollment_id);

CREATE INDEX idx_examination_results_status
    ON public.examination_results (tenant_id, result_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_examination_results_deleted
    ON public.examination_results (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_examination_results_updated_at
BEFORE UPDATE ON public.examination_results
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.examination_results ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 035
-- ============================================