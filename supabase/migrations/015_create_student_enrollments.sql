
-- ============================================
-- Migration 015: Create Student Enrollments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.student_enrollments (
    enrollment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    student_id UUID NOT NULL
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    class_id UUID NOT NULL
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    section_id UUID NOT NULL
        REFERENCES public.sections(section_id)
        ON DELETE RESTRICT,

    enrollment_date DATE NOT NULL DEFAULT CURRENT_DATE,

    enrollment_status VARCHAR(30) NOT NULL DEFAULT 'active',

    remarks TEXT,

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

    CONSTRAINT uq_student_enrollments_student_year
        UNIQUE (tenant_id, student_id, academic_year_id),

    CONSTRAINT chk_student_enrollments_status
        CHECK (
            enrollment_status IN (
                'active',
                'promoted',
                'transferred',
                'withdrawn',
                'completed'
            )
        ),

    CONSTRAINT chk_student_enrollments_deletion_status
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
-- Date and Relationship Validation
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
    -- Enrollment date validation
    IF NEW.enrollment_date > CURRENT_DATE THEN
        RAISE EXCEPTION 'Enrollment date cannot be in the future';
    END IF;

    -- Validate student
    SELECT tenant_id, is_deleted, student_status
    INTO student_tenant_id, student_deleted, student_status_value
    FROM public.students
    WHERE student_id = NEW.student_id
    FOR KEY SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student does not exist';
    END IF;

    IF student_tenant_id <> NEW.tenant_id
       OR student_deleted
       OR student_status_value <> 'active' THEN
        RAISE EXCEPTION
            'Student is deleted, inactive, or belongs to another school';
    END IF;

    -- Validate academic year
    SELECT tenant_id, is_deleted
    INTO academic_tenant_id, academic_deleted
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id
    FOR KEY SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Academic year does not exist';
    END IF;

    IF academic_tenant_id <> NEW.tenant_id OR academic_deleted THEN
        RAISE EXCEPTION
            'Academic year is deleted or belongs to another school';
    END IF;

    -- Validate class
    SELECT tenant_id, is_deleted
    INTO class_tenant_id, class_deleted
    FROM public.classes
    WHERE class_id = NEW.class_id
    FOR KEY SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Class does not exist';
    END IF;

    IF class_tenant_id <> NEW.tenant_id OR class_deleted THEN
        RAISE EXCEPTION
            'Class is deleted or belongs to another school';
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
    WHERE section_id = NEW.section_id
    FOR KEY SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Section does not exist';
    END IF;

    IF section_tenant_id <> NEW.tenant_id OR section_deleted THEN
        RAISE EXCEPTION
            'Section is deleted or belongs to another school';
    END IF;

    IF section_class_id <> NEW.class_id THEN
        RAISE EXCEPTION
            'Section does not belong to the selected class';
    END IF;

    IF section_academic_year_id <> NEW.academic_year_id THEN
        RAISE EXCEPTION
            'Section does not belong to the selected academic year';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_student_enrollment
BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_id,
    academic_year_id,
    class_id,
    section_id,
    enrollment_date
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
    ON public.student_enrollments (tenant_id, enrollment_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_student_enrollments_deleted
    ON public.student_enrollments (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_student_enrollments_updated_at
BEFORE UPDATE ON public.student_enrollments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.student_enrollments ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 015
-- ============================================
