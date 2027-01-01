
-- ============================================
-- Migration 021: Teacher Class Subject Assignments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.teacher_class_subject_assignments (
    teacher_assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    teacher_staff_id UUID NOT NULL
        REFERENCES public.staff(staff_id)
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

    start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    end_date DATE,

    is_class_teacher BOOLEAN NOT NULL DEFAULT FALSE,

    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            assignment_status IN (
                'active',
                'inactive',
                'completed'
            )
        ),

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

    CONSTRAINT chk_teacher_assignment_dates
        CHECK (
            end_date IS NULL
            OR end_date >= start_date
        ),

    CONSTRAINT chk_teacher_assignment_deletion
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
-- Relationship Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_teacher_class_subject_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant_id UUID;
    v_deleted BOOLEAN;
    v_status VARCHAR(30);

    v_section_class_id UUID;
    v_section_year_id UUID;
BEGIN
    -- Validate teacher
    SELECT tenant_id, is_deleted, employment_status
    INTO v_tenant_id, v_deleted, v_status
    FROM public.staff
    WHERE staff_id = NEW.teacher_staff_id
    FOR SHARE;

    IF NOT FOUND
       OR v_tenant_id <> NEW.tenant_id
       OR v_deleted
       OR v_status <> 'active' THEN
        RAISE EXCEPTION 'Teacher must be active and belong to this school';
    END IF;

    -- Validate academic year
    SELECT tenant_id, is_deleted
    INTO v_tenant_id, v_deleted
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id
    FOR SHARE;

    IF NOT FOUND
       OR v_tenant_id <> NEW.tenant_id
       OR v_deleted THEN
        RAISE EXCEPTION 'Invalid academic year for this school';
    END IF;

    -- Validate class
    SELECT tenant_id, is_deleted
    INTO v_tenant_id, v_deleted
    FROM public.classes
    WHERE class_id = NEW.class_id
    FOR SHARE;

    IF NOT FOUND
       OR v_tenant_id <> NEW.tenant_id
       OR v_deleted THEN
        RAISE EXCEPTION 'Invalid class for this school';
    END IF;

    -- Validate section belongs to selected class and year
    SELECT tenant_id, class_id, academic_year_id, is_deleted
    INTO v_tenant_id, v_section_class_id, v_section_year_id, v_deleted
    FROM public.sections
    WHERE section_id = NEW.section_id
    FOR SHARE;

    IF NOT FOUND
       OR v_tenant_id <> NEW.tenant_id
       OR v_deleted
       OR v_section_class_id <> NEW.class_id
       OR v_section_year_id <> NEW.academic_year_id THEN
        RAISE EXCEPTION 'Invalid section, class or academic year combination';
    END IF;

    -- Validate subject
    SELECT tenant_id, is_deleted
    INTO v_tenant_id, v_deleted
    FROM public.subjects
    WHERE subject_id = NEW.subject_id
    FOR SHARE;

    IF NOT FOUND
       OR v_tenant_id <> NEW.tenant_id
       OR v_deleted THEN
        RAISE EXCEPTION 'Invalid subject for this school';
    END IF;

    -- Subject must be assigned to the selected class and year.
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
            'Subject is not assigned to this class and academic year';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_teacher_class_subject_assignment
BEFORE INSERT OR UPDATE OF
    tenant_id,
    teacher_staff_id,
    academic_year_id,
    class_id,
    section_id,
    subject_id
ON public.teacher_class_subject_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_teacher_class_subject_assignment();

-- ============================================
-- Prevent Duplicate Active Assignments
-- ============================================

CREATE UNIQUE INDEX uq_teacher_subject_section_active
ON public.teacher_class_subject_assignments (
    tenant_id,
    teacher_staff_id,
    academic_year_id,
    section_id,
    subject_id
)
WHERE is_deleted = FALSE
  AND assignment_status = 'active';

-- One active class teacher per section per academic year.
CREATE UNIQUE INDEX uq_teacher_class_teacher_active
ON public.teacher_class_subject_assignments (
    tenant_id,
    academic_year_id,
    section_id
)
WHERE is_class_teacher = TRUE
  AND is_deleted = FALSE
  AND assignment_status = 'active';

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_teacher_assignments_tenant
    ON public.teacher_class_subject_assignments (tenant_id);

CREATE INDEX idx_teacher_assignments_staff
    ON public.teacher_class_subject_assignments (teacher_staff_id);

CREATE INDEX idx_teacher_assignments_academic_year
    ON public.teacher_class_subject_assignments (tenant_id, academic_year_id);

CREATE INDEX idx_teacher_assignments_class_section
    ON public.teacher_class_subject_assignments (tenant_id, class_id, section_id);

CREATE INDEX idx_teacher_assignments_subject
    ON public.teacher_class_subject_assignments (tenant_id, subject_id);

CREATE INDEX idx_teacher_assignments_status
    ON public.teacher_class_subject_assignments (tenant_id, assignment_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_teacher_assignments_deleted
    ON public.teacher_class_subject_assignments (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_teacher_assignments_updated_at
BEFORE UPDATE ON public.teacher_class_subject_assignments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.teacher_class_subject_assignments ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 021
-- ============================================
