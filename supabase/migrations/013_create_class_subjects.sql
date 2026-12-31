
-- ============================================
-- Migration 013: Create Class Subjects Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.class_subjects (

    -- Primary identification
    class_subject_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_class_subjects_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Class relationship
    class_id UUID NOT NULL,

    CONSTRAINT fk_class_subjects_class
        FOREIGN KEY (class_id)
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    -- Subject relationship
    subject_id UUID NOT NULL,

    CONSTRAINT fk_class_subjects_subject
        FOREIGN KEY (subject_id)
        REFERENCES public.subjects(subject_id)
        ON DELETE RESTRICT,

    -- Academic year relationship
    academic_year_id UUID NOT NULL,

    CONSTRAINT fk_class_subjects_academic_year
        FOREIGN KEY (academic_year_id)
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    -- Subject configuration
    is_compulsory BOOLEAN NOT NULL DEFAULT TRUE,

    -- Optional weekly periods
    weekly_periods INTEGER,

    -- Subject status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'inactive')
        ),

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Prevent duplicate subject assignments
    -- including soft-deleted assignments.
    CONSTRAINT uq_class_subjects_assignment
        UNIQUE (tenant_id, class_id, subject_id, academic_year_id),

    -- Weekly period validation
    CONSTRAINT chk_class_subjects_weekly_periods
        CHECK (
            weekly_periods IS NULL
            OR weekly_periods > 0
        ),

    -- Deletion consistency
    CONSTRAINT chk_class_subjects_deletion_status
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

CREATE OR REPLACE FUNCTION public.validate_class_subject_tenant()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    class_tenant_id UUID;
    class_deleted BOOLEAN;

    subject_tenant_id UUID;
    subject_deleted BOOLEAN;

    academic_tenant_id UUID;
    academic_deleted BOOLEAN;
BEGIN

    -- Validate class ownership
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
        RAISE EXCEPTION 'Cannot assign subjects to a deleted class';
    END IF;

    -- Validate subject ownership
    SELECT tenant_id, is_deleted
    INTO subject_tenant_id, subject_deleted
    FROM public.subjects
    WHERE subject_id = NEW.subject_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Subject does not exist';
    END IF;

    IF subject_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Subject belongs to another school';
    END IF;

    IF subject_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot assign a deleted subject';
    END IF;

    -- Validate academic year ownership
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
        RAISE EXCEPTION 'Cannot assign subjects to a deleted academic year';
    END IF;

    RETURN NEW;

END;
$$;

-- Validate relationships before inserting or updating
CREATE TRIGGER trg_validate_class_subject_tenant
BEFORE INSERT OR UPDATE OF tenant_id, class_id, subject_id, academic_year_id
ON public.class_subjects
FOR EACH ROW
EXECUTE FUNCTION public.validate_class_subject_tenant();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_class_subjects_tenant_id
ON public.class_subjects (tenant_id);

CREATE INDEX idx_class_subjects_class_id
ON public.class_subjects (class_id);

CREATE INDEX idx_class_subjects_subject_id
ON public.class_subjects (subject_id);

CREATE INDEX idx_class_subjects_academic_year_id
ON public.class_subjects (academic_year_id);

CREATE INDEX idx_class_subjects_status
ON public.class_subjects (tenant_id, status);

CREATE INDEX idx_class_subjects_deleted
ON public.class_subjects (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 013
-- ============================================
