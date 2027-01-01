-- =====================================================
-- Migration 038: Create Homework
-- =====================================================

CREATE TABLE homework (

    homework_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    academic_year_id UUID NOT NULL
        REFERENCES academic_years(academic_year_id),

    class_id UUID NOT NULL
        REFERENCES classes(class_id),

    section_id UUID NOT NULL
        REFERENCES sections(section_id),

    subject_id UUID NOT NULL
        REFERENCES subjects(subject_id),

    teacher_assignment_id UUID NOT NULL
        REFERENCES teacher_class_subject_assignments(teacher_assignment_id),

    homework_title VARCHAR(200) NOT NULL,

    homework_description TEXT NOT NULL,

    homework_date DATE NOT NULL DEFAULT CURRENT_DATE,

    submission_date DATE,

    publication_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            publication_status IN ('draft', 'published', 'cancelled')
        ),

    published_at TIMESTAMPTZ,

    created_by UUID NOT NULL
        REFERENCES user_accounts(user_id),

    updated_by UUID
        REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT chk_homework_submission_date
        CHECK (
            submission_date IS NULL
            OR submission_date >= homework_date
        ),

    CONSTRAINT chk_homework_publication
        CHECK (
            (
                publication_status = 'published'
                AND published_at IS NOT NULL
            )
            OR
            (
                publication_status <> 'published'
                AND published_at IS NULL
            )
        ),

    CONSTRAINT chk_homework_deletion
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
-- Validate Homework Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_homework()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_year_tenant UUID;
    v_class_tenant UUID;
    v_section_tenant UUID;
    v_section_class UUID;
    v_section_year UUID;
    v_subject_tenant UUID;

    v_assignment_tenant UUID;
    v_assignment_year UUID;
    v_assignment_class UUID;
    v_assignment_section UUID;
    v_assignment_subject UUID;
    v_assignment_status VARCHAR(20);
BEGIN

    SELECT tenant_id
    INTO v_year_tenant
    FROM academic_years
    WHERE academic_year_id = NEW.academic_year_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid academic year.';
    END IF;


    SELECT tenant_id
    INTO v_class_tenant
    FROM classes
    WHERE class_id = NEW.class_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid class.';
    END IF;


    SELECT tenant_id, class_id, academic_year_id
    INTO v_section_tenant, v_section_class, v_section_year
    FROM sections
    WHERE section_id = NEW.section_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid section.';
    END IF;


    SELECT tenant_id
    INTO v_subject_tenant
    FROM subjects
    WHERE subject_id = NEW.subject_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid subject.';
    END IF;


    SELECT
        tenant_id,
        academic_year_id,
        class_id,
        section_id,
        subject_id,
        assignment_status
    INTO
        v_assignment_tenant,
        v_assignment_year,
        v_assignment_class,
        v_assignment_section,
        v_assignment_subject,
        v_assignment_status
    FROM teacher_class_subject_assignments
    WHERE teacher_assignment_id = NEW.teacher_assignment_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid teacher assignment.';
    END IF;


    IF NEW.tenant_id <> v_year_tenant
       OR NEW.tenant_id <> v_class_tenant
       OR NEW.tenant_id <> v_section_tenant
       OR NEW.tenant_id <> v_subject_tenant
       OR NEW.tenant_id <> v_assignment_tenant THEN

        RAISE EXCEPTION
            'Homework records must belong to the same school.';

    END IF;


    IF v_section_class <> NEW.class_id
       OR v_section_year <> NEW.academic_year_id THEN

        RAISE EXCEPTION
            'Selected section does not belong to the selected class and academic year.';

    END IF;


    IF v_assignment_year <> NEW.academic_year_id
       OR v_assignment_class <> NEW.class_id
       OR v_assignment_section <> NEW.section_id
       OR v_assignment_subject <> NEW.subject_id THEN

        RAISE EXCEPTION
            'Teacher assignment does not match the selected homework class, section, year and subject.';

    END IF;


    IF v_assignment_status <> 'active' THEN
        RAISE EXCEPTION
            'Only active teacher assignments can create homework.';
    END IF;


    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_homework

BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    class_id,
    section_id,
    subject_id,
    teacher_assignment_id

ON homework

FOR EACH ROW

EXECUTE FUNCTION validate_homework();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_homework_tenant
    ON homework(tenant_id);

CREATE INDEX idx_homework_academic_year
    ON homework(academic_year_id);

CREATE INDEX idx_homework_class_section
    ON homework(class_id, section_id);

CREATE INDEX idx_homework_subject
    ON homework(subject_id);

CREATE INDEX idx_homework_teacher_assignment
    ON homework(teacher_assignment_id);

CREATE INDEX idx_homework_date
    ON homework(homework_date);

CREATE INDEX idx_homework_publication_status
    ON homework(publication_status);

CREATE INDEX idx_homework_deleted
    ON homework(is_deleted);


-- =====================================================
-- End of Migration 038
-- =====================================================