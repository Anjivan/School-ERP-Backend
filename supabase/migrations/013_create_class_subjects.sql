
-- ============================================
-- Migration 013: Create Class Subjects Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.class_subjects (
    class_subject_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    class_id UUID NOT NULL
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    subject_id UUID NOT NULL
        REFERENCES public.subjects(subject_id)
        ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    is_compulsory BOOLEAN NOT NULL DEFAULT TRUE,

    weekly_periods INTEGER,

    status VARCHAR(20) NOT NULL DEFAULT 'active',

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

    CONSTRAINT chk_class_subjects_weekly_periods
        CHECK (weekly_periods IS NULL OR weekly_periods > 0),

    CONSTRAINT chk_class_subjects_status
        CHECK (status IN ('active', 'inactive')),

    CONSTRAINT chk_class_subjects_deletion_status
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
        ),

    CONSTRAINT uq_class_subjects_assignment
        UNIQUE (tenant_id, class_id, subject_id, academic_year_id)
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
            'Class is deleted or does not belong to this school';
    END IF;

    -- Validate subject
    SELECT tenant_id, is_deleted
    INTO subject_tenant_id, subject_deleted
    FROM public.subjects
    WHERE subject_id = NEW.subject_id
    FOR KEY SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Subject does not exist';
    END IF;

    IF subject_tenant_id <> NEW.tenant_id OR subject_deleted THEN
        RAISE EXCEPTION
            'Subject is deleted or does not belong to this school';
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
            'Academic year is deleted or does not belong to this school';
    END IF;

    RETURN NEW;
END;
$$;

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
    ON public.class_subjects (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_class_subjects_deleted
    ON public.class_subjects (deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_class_subjects_updated_at
BEFORE UPDATE ON public.class_subjects
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.class_subjects ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 013
-- ============================================
