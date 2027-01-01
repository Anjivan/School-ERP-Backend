
-- ============================================
-- Migration 011: Create Sections Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.sections (
    section_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    class_id UUID NOT NULL
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    section_code VARCHAR(50) NOT NULL,
    section_name VARCHAR(100) NOT NULL,

    student_capacity INTEGER,
    display_order INTEGER NOT NULL DEFAULT 0,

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

    CONSTRAINT chk_sections_code_not_empty
        CHECK (btrim(section_code) <> ''),

    CONSTRAINT chk_sections_name_not_empty
        CHECK (btrim(section_name) <> ''),

    CONSTRAINT chk_sections_student_capacity
        CHECK (
            student_capacity IS NULL
            OR student_capacity > 0
        ),

    CONSTRAINT chk_sections_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_sections_status
        CHECK (status IN ('active', 'inactive')),

    CONSTRAINT chk_sections_deletion_status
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

    -- Restore existing sections instead of duplicating them.
    CONSTRAINT uq_sections_class_year_code
        UNIQUE (tenant_id, class_id, academic_year_id, section_code)
);

-- ============================================
-- Tenant and Relationship Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_section_tenant()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    class_tenant_id UUID;
    class_deleted BOOLEAN;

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

    IF class_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Class belongs to another school';
    END IF;

    IF class_deleted THEN
        RAISE EXCEPTION 'Cannot use a deleted class';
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

    IF academic_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Academic year belongs to another school';
    END IF;

    IF academic_deleted THEN
        RAISE EXCEPTION 'Cannot use a deleted academic year';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_section_tenant
BEFORE INSERT OR UPDATE OF tenant_id, class_id, academic_year_id
ON public.sections
FOR EACH ROW
EXECUTE FUNCTION public.validate_section_tenant();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_sections_tenant_id
    ON public.sections (tenant_id);

CREATE INDEX idx_sections_class_id
    ON public.sections (class_id);

CREATE INDEX idx_sections_academic_year_id
    ON public.sections (academic_year_id);

CREATE INDEX idx_sections_display_order
    ON public.sections (tenant_id, academic_year_id, display_order);

CREATE INDEX idx_sections_status
    ON public.sections (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_sections_deleted
    ON public.sections (deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_sections_updated_at
BEFORE UPDATE ON public.sections
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.sections ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 011
-- ============================================
