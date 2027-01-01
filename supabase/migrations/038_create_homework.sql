
-- ============================================
-- Migration 038: Create Homework
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.homework (
    homework_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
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

    subject_id UUID NOT NULL
        REFERENCES public.subjects(subject_id)
        ON DELETE RESTRICT,

    teacher_assignment_id UUID NOT NULL
        REFERENCES public.teacher_class_subject_assignments(teacher_assignment_id)
        ON DELETE RESTRICT,

    homework_title VARCHAR(200) NOT NULL,
    homework_description TEXT NOT NULL,

    homework_date DATE NOT NULL DEFAULT CURRENT_DATE,
    submission_date DATE,

    publication_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            publication_status IN ('draft', 'published', 'cancelled')
        ),

    published_at TIMESTAMPTZ,
    published_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_by UUID NOT NULL
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_homework_title
        CHECK (BTRIM(homework_title) <> ''),

    CONSTRAINT chk_homework_description
        CHECK (BTRIM(homework_description) <> ''),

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
                AND published_by IS NOT NULL
            )
            OR
            (
                publication_status IN ('draft', 'cancelled')
                AND published_at IS NULL
                AND published_by IS NULL
            )
        ),

    CONSTRAINT chk_homework_deletion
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
-- Validate Homework Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_homework()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant UUID;
    v_year_status VARCHAR(20);

    v_class_status VARCHAR(20);

    v_section_tenant UUID;
    v_section_class UUID;
    v_section_year UUID;
    v_section_status VARCHAR(20);

    v_subject_tenant UUID;
    v_subject_status VARCHAR(20);

    v_assignment_tenant UUID;
    v_assignment_year UUID;
    v_assignment_class UUID;
    v_assignment_section UUID;
    v_assignment_subject UUID;
    v_assignment_status VARCHAR(20);
    v_assignment_start DATE;
    v_assignment_end DATE;
BEGIN
    -- Validate academic year.
    SELECT tenant_id, status
    INTO v_tenant, v_year_status
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND OR v_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Invalid academic year for this school';
    END IF;

    -- Validate class.
    SELECT tenant_id, status
    INTO v_tenant, v_class_status
    FROM public.classes
    WHERE class_id = NEW.class_id
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND
        OR v_tenant <> NEW.tenant_id
        OR v_class_status <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive class';
    END IF;

    -- Validate section.
    SELECT tenant_id, class_id, academic_year_id, status
    INTO
        v_section_tenant,
        v_section_class,
        v_section_year,
        v_section_status
    FROM public.sections
    WHERE section_id = NEW.section_id
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND
        OR v_section_tenant <> NEW.tenant_id
        OR v_section_status <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive section';
    END IF;

    IF v_section_class <> NEW.class_id
        OR v_section_year <> NEW.academic_year_id THEN
        RAISE EXCEPTION
            'Section does not belong to the selected class and academic year';
    END IF;

    -- Validate subject.
    SELECT tenant_id, status
    INTO v_subject_tenant, v_subject_status
    FROM public.subjects
    WHERE subject_id = NEW.subject_id
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND
        OR v_subject_tenant <> NEW.tenant_id
        OR v_subject_status <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive subject';
    END IF;

    -- Validate class-subject assignment.
    PERFORM 1
    FROM public.class_subjects
    WHERE tenant_id = NEW.tenant_id
      AND class_id = NEW.class_id
      AND subject_id = NEW.subject_id
      AND academic_year_id = NEW.academic_year_id
      AND status = 'active'
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Subject is not assigned to this class for the selected academic year';
    END IF;

    -- Validate teacher assignment.
    SELECT
        tenant_id,
        academic_year_id,
        class_id,
        section_id,
        subject_id,
        assignment_status,
        start_date,
        end_date
    INTO
        v_assignment_tenant,
        v_assignment_year,
        v_assignment_class,
        v_assignment_section,
        v_assignment_subject,
        v_assignment_status,
        v_assignment_start,
        v_assignment_end
    FROM public.teacher_class_subject_assignments
    WHERE teacher_assignment_id = NEW.teacher_assignment_id
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND
        OR v_assignment_tenant <> NEW.tenant_id
        OR v_assignment_status <> 'active' THEN
        RAISE EXCEPTION
            'Invalid or inactive teacher assignment';
    END IF;

    IF v_assignment_year <> NEW.academic_year_id
        OR v_assignment_class <> NEW.class_id
        OR v_assignment_section <> NEW.section_id
        OR v_assignment_subject <> NEW.subject_id THEN
        RAISE EXCEPTION
            'Teacher assignment does not match the homework class, section, year and subject';
    END IF;

    -- Homework date must fall within the teacher assignment dates.
    IF NEW.homework_date < v_assignment_start
        OR (
            v_assignment_end IS NOT NULL
            AND NEW.homework_date > v_assignment_end
        ) THEN
        RAISE EXCEPTION
            'Homework date falls outside the teacher assignment period';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_homework
BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    class_id,
    section_id,
    subject_id,
    teacher_assignment_id,
    homework_date
ON public.homework
FOR EACH ROW
EXECUTE FUNCTION public.validate_homework();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_homework_tenant
    ON public.homework (tenant_id);

CREATE INDEX idx_homework_academic_year
    ON public.homework (academic_year_id);

CREATE INDEX idx_homework_class_section
    ON public.homework (class_id, section_id);

CREATE INDEX idx_homework_subject
    ON public.homework (subject_id);

CREATE INDEX idx_homework_teacher_assignment
    ON public.homework (teacher_assignment_id);

CREATE INDEX idx_homework_date
    ON public.homework (tenant_id, homework_date)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_homework_publication_status
    ON public.homework (tenant_id, publication_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_homework_deleted
    ON public.homework (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_homework_updated_at
BEFORE UPDATE ON public.homework
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.homework ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 038
-- ============================================
