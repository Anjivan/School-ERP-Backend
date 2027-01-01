-- =====================================================
-- Migration 037: Examination Report Card Remarks
-- =====================================================

CREATE TABLE examination_report_remarks (

    report_remark_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    examination_id UUID NOT NULL
        REFERENCES examinations(examination_id),

    student_id UUID NOT NULL
        REFERENCES students(student_id),

    enrollment_id UUID NOT NULL
        REFERENCES student_enrollments(enrollment_id),

    teacher_remarks TEXT,

    principal_remarks TEXT,

    attendance_remarks TEXT,

    entered_by UUID
        REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT uq_examination_student_remarks
        UNIQUE (examination_id, student_id),

    CONSTRAINT chk_examination_report_remark_deletion
        CHECK (
            (
                is_deleted = FALSE
                AND deleted_at IS NULL
            )
            OR
            (
                is_deleted = TRUE
                AND deleted_at IS NOT NULL
            )
        )

);


-- =====================================================
-- Validate Examination Report Remark Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_examination_report_remark()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_exam_tenant UUID;
    v_exam_year UUID;

    v_student_tenant UUID;

    v_enrollment_tenant UUID;
    v_enrollment_student UUID;
    v_enrollment_year UUID;
BEGIN

    -- Validate examination

    SELECT tenant_id, academic_year_id
    INTO v_exam_tenant, v_exam_year
    FROM examinations
    WHERE examination_id = NEW.examination_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid or deleted examination.';
    END IF;


    -- Validate student

    SELECT tenant_id
    INTO v_student_tenant
    FROM students
    WHERE student_id = NEW.student_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid or deleted student.';
    END IF;


    -- Validate enrollment

    SELECT
        tenant_id,
        student_id,
        academic_year_id
    INTO
        v_enrollment_tenant,
        v_enrollment_student,
        v_enrollment_year
    FROM student_enrollments
    WHERE enrollment_id = NEW.enrollment_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid or deleted student enrollment.';
    END IF;


    -- Validate tenant ownership

    IF NEW.tenant_id <> v_exam_tenant
       OR NEW.tenant_id <> v_student_tenant
       OR NEW.tenant_id <> v_enrollment_tenant THEN

        RAISE EXCEPTION
            'Report remarks must belong to the same school.';

    END IF;


    -- Validate student and enrollment

    IF NEW.student_id <> v_enrollment_student THEN

        RAISE EXCEPTION
            'Enrollment does not belong to the selected student.';

    END IF;


    -- Validate academic year

    IF v_exam_year <> v_enrollment_year THEN

        RAISE EXCEPTION
            'Student enrollment does not match the examination academic year.';

    END IF;


    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_examination_report_remark

BEFORE INSERT OR UPDATE OF
    tenant_id,
    examination_id,
    student_id,
    enrollment_id

ON examination_report_remarks

FOR EACH ROW

EXECUTE FUNCTION validate_examination_report_remark();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_examination_report_remarks_tenant
    ON examination_report_remarks(tenant_id);

CREATE INDEX idx_examination_report_remarks_exam
    ON examination_report_remarks(examination_id);

CREATE INDEX idx_examination_report_remarks_student
    ON examination_report_remarks(student_id);

CREATE INDEX idx_examination_report_remarks_enrollment
    ON examination_report_remarks(enrollment_id);

CREATE INDEX idx_examination_report_remarks_deleted
    ON examination_report_remarks(is_deleted);


-- =====================================================
-- End of Migration 037
-- =====================================================