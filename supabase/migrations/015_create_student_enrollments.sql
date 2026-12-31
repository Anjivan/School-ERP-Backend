
-- ============================================
-- Migration 015: Create Student Enrollments Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.student_enrollments (

    -- Primary identification
    enrollment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_student_enrollments_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Student relationship
    student_id UUID NOT NULL,

    CONSTRAINT fk_student_enrollments_student
        FOREIGN KEY (student_id)
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

    -- Academic year relationship
    academic_year_id UUID NOT NULL,

    CONSTRAINT fk_student_enrollments_academic_year
        FOREIGN KEY (academic_year_id)
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    -- Class relationship
    class_id UUID NOT NULL,

    CONSTRAINT fk_student_enrollments_class
        FOREIGN KEY (class_id)
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    -- Section relationship
    section_id UUID NOT NULL,

    CONSTRAINT fk_student_enrollments_section
        FOREIGN KEY (section_id)
        REFERENCES public.sections(section_id)
        ON DELETE RESTRICT,

    -- Enrollment information
    enrollment_date DATE NOT NULL DEFAULT CURRENT_DATE,

    enrollment_status VARCHAR(30) NOT NULL DEFAULT 'active'
        CHECK (
            enrollment_status IN (
                'active',
                'promoted',
                'transferred',
                'withdrawn',
                'completed'
            )
        ),

    -- Optional remarks
    remarks TEXT,

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- One enrollment per student per academic year.
    -- Historical records remain unique even when soft-deleted.
    CONSTRAINT uq_student_enrollments_student_year
        UNIQUE (tenant_id, student_id, academic_year_id),

    -- Enrollment date validation
    CONSTRAINT chk_student_enrollments_date
        CHECK (enrollment_date <= CURRENT_DATE),

    -- Deletion consistency
    CONSTRAINT chk_student_enrollments_deletion_status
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
-- Tenant and Relationship Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_student_enrollment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    student_tenant_id UUID;
    student_deleted BOOLEAN;
    student_status_value VARCHAR(30);

    academic_tenant_id UUID;
    academic_deleted BOOLEAN;

    class_tenant_id UUID;
    class_deleted BOOLEAN;

    section_tenant_id UUID;
    section_class_id UUID;
    section_academic_year_id UUID;
    section_deleted BOOLEAN;
BEGIN

    -- Validate student
    SELECT tenant_id, is_deleted, student_status
    INTO student_tenant_id, student_deleted, student_status_value
    FROM public.students
    WHERE student_id = NEW.student_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student does not exist';
    END IF;

    IF student_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Student belongs to another school';
    END IF;

    IF student_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot enroll a deleted student';
    END IF;

    IF student_status_value <> 'active' THEN
        RAISE EXCEPTION 'Only active students can receive new enrollments';
    END IF;

    -- Validate academic year
    SELECT tenant_id, is_deleted
    INTO academic_tenant_id, academic_deleted
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Academic year does not exist';
    END IF;

    IF academic_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Academic year belongs to another school';
    END IF;

    IF academic_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot enroll a student in a deleted academic year';
    END IF;

    -- Validate class
    SELECT tenant_id, is_deleted
    INTO class_tenant_id, class_deleted
    FROM public.classes
    WHERE class_id = NEW.class_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Class does not exist';
    END IF;

    IF class_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Class belongs to another school';
    END IF;

    IF class_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot enroll a student in a deleted class';
    END IF;

    -- Validate section
    SELECT
        tenant_id,
        class_id,
        academic_year_id,
        is_deleted
    INTO
        section_tenant_id,
        section_class_id,
        section_academic_year_id,
        section_deleted
    FROM public.sections
    WHERE section_id = NEW.section_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Section does not exist';
    END IF;

    IF section_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Section belongs to another school';
    END IF;

    IF section_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot enroll a student in a deleted section';
    END IF;

    IF section_class_id <> NEW.class_id THEN
        RAISE EXCEPTION 'Selected section does not belong to the selected class';
    END IF;

    IF section_academic_year_id <> NEW.academic_year_id THEN
        RAISE EXCEPTION 'Selected section does not belong to the selected academic year';
    END IF;

    RETURN NEW;

END;
$$;

-- Validate relationships before insertion or updates
CREATE TRIGGER trg_validate_student_enrollment
BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_id,
    academic_year_id,
    class_id,
    section_id
ON public.student_enrollments
FOR EACH ROW
EXECUTE FUNCTION public.validate_student_enrollment();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_student_enrollments_tenant_id
ON public.student_enrollments (tenant_id);

CREATE INDEX idx_student_enrollments_student_id
ON public.student_enrollments (student_id);

CREATE INDEX idx_student_enrollments_academic_year_id
ON public.student_enrollments (academic_year_id);

CREATE INDEX idx_student_enrollments_class_id
ON public.student_enrollments (class_id);

CREATE INDEX idx_student_enrollments_section_id
ON public.student_enrollments (section_id);

CREATE INDEX idx_student_enrollments_status
ON public.student_enrollments (tenant_id, enrollment_status);

CREATE INDEX idx_student_enrollments_deleted
ON public.student_enrollments (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 015
-- ============================================
