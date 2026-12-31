-- =====================================================
-- Migration 035: Create Examination Results
-- =====================================================

CREATE TABLE examination_results (
    examination_result_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    examination_subject_id UUID NOT NULL
        REFERENCES examination_subjects(examination_subject_id),

    student_id UUID NOT NULL
        REFERENCES students(student_id),

    enrollment_id UUID NOT NULL
        REFERENCES student_enrollments(enrollment_id),

    marks_obtained NUMERIC(7,2),

    result_status VARCHAR(20) NOT NULL DEFAULT 'present'
        CHECK (
            result_status IN (
                'present',
                'absent',
                'exempted'
            )
        ),

    remarks TEXT,

    entered_by UUID
        REFERENCES user_accounts(user_id),

    entered_at TIMESTAMPTZ DEFAULT NOW(),

    updated_at TIMESTAMPTZ DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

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
            )
            OR
            (
                is_deleted = TRUE
                AND deleted_at IS NOT NULL
            )
        )
);


-- =====================================================
-- Validate Examination Result Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_examination_result()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_subject_tenant UUID;
    v_exam_tenant UUID;
    v_exam_class UUID;
    v_exam_section UUID;
    v_exam_year UUID;

    v_student_tenant UUID;

    v_enrollment_tenant UUID;
    v_enrollment_student UUID;
    v_enrollment_class UUID;
    v_enrollment_section UUID;
    v_enrollment_year UUID;

    v_maximum_marks NUMERIC(7,2);
BEGIN

    -- Get examination subject and examination details

    SELECT
        es.tenant_id,
        ecs.class_id,
        ecs.section_id,
        e.academic_year_id,
        e.tenant_id,
        es.maximum_marks
    INTO
        v_subject_tenant,
        v_exam_class,
        v_exam_section,
        v_exam_year,
        v_exam_tenant,
        v_maximum_marks
    FROM examination_subjects es
    JOIN examination_class_sections ecs
        ON ecs.examination_class_section_id =
           es.examination_class_section_id
    JOIN examinations e
        ON e.examination_id = ecs.examination_id
    WHERE es.examination_subject_id =
          NEW.examination_subject_id
      AND es.is_deleted = FALSE
      AND ecs.is_deleted = FALSE
      AND e.is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid or deleted examination subject.';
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


    -- Validate student enrollment

    SELECT
        tenant_id,
        student_id,
        class_id,
        section_id,
        academic_year_id
    INTO
        v_enrollment_tenant,
        v_enrollment_student,
        v_enrollment_class,
        v_enrollment_section,
        v_enrollment_year
    FROM student_enrollments
    WHERE enrollment_id = NEW.enrollment_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid or deleted student enrollment.';
    END IF;


    -- Validate school ownership

    IF NEW.tenant_id <> v_subject_tenant
       OR NEW.tenant_id <> v_exam_tenant
       OR NEW.tenant_id <> v_student_tenant
       OR NEW.tenant_id <> v_enrollment_tenant THEN

        RAISE EXCEPTION
            'Examination result records must belong to the same school.';

    END IF;


    -- Validate student and enrollment relationship

    IF NEW.student_id <> v_enrollment_student THEN

        RAISE EXCEPTION
            'The enrollment does not belong to the selected student.';

    END IF;


    -- Validate class, section and academic year

    IF v_enrollment_class <> v_exam_class
       OR v_enrollment_section <> v_exam_section
       OR v_enrollment_year <> v_exam_year THEN

        RAISE EXCEPTION
            'The student enrollment does not match the examination class, section and academic year.';

    END IF;


    -- Validate maximum marks

    IF NEW.marks_obtained IS NOT NULL
       AND NEW.marks_obtained > v_maximum_marks THEN

        RAISE EXCEPTION
            'Marks obtained cannot exceed maximum marks.';

    END IF;


    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Examination Result Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_examination_result

BEFORE INSERT OR UPDATE OF
    tenant_id,
    examination_subject_id,
    student_id,
    enrollment_id,
    marks_obtained,
    result_status

ON examination_results

FOR EACH ROW

EXECUTE FUNCTION validate_examination_result();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_examination_results_tenant
    ON examination_results(tenant_id);

CREATE INDEX idx_examination_results_subject
    ON examination_results(examination_subject_id);

CREATE INDEX idx_examination_results_student
    ON examination_results(student_id);

CREATE INDEX idx_examination_results_enrollment
    ON examination_results(enrollment_id);

CREATE INDEX idx_examination_results_status
    ON examination_results(result_status);

CREATE INDEX idx_examination_results_deleted
    ON examination_results(is_deleted);


-- =====================================================
-- End of Migration 035
-- =====================================================