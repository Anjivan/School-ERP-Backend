
-- ============================================
-- Migration 011: Create Sections Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.sections (

    -- Primary identification
    section_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_sections_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Class relationship
    class_id UUID NOT NULL,

    CONSTRAINT fk_sections_class
        FOREIGN KEY (class_id)
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    -- Academic year relationship
    academic_year_id UUID NOT NULL,

    CONSTRAINT fk_sections_academic_year
        FOREIGN KEY (academic_year_id)
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    -- Section information
    section_code VARCHAR(50) NOT NULL,
    section_name VARCHAR(100) NOT NULL,

    -- Optional student capacity
    student_capacity INTEGER,

    -- Display ordering
    display_order INTEGER NOT NULL DEFAULT 0,

    -- Section status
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

    -- Prevent duplicate section codes
    -- within the same class and academic year.
    CONSTRAINT uq_sections_class_year_code
        UNIQUE (tenant_id, class_id, academic_year_id, section_code),

    -- Capacity validation
    CONSTRAINT chk_sections_student_capacity
        CHECK (
            student_capacity IS NULL
            OR student_capacity > 0
        ),

    -- Deletion consistency
    CONSTRAINT chk_sections_deletion_status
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

    -- Validate the class belongs to the same school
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
        RAISE EXCEPTION 'Cannot create a section for a deleted class';
    END IF;

    -- Validate the academic year belongs to the same school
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
        RAISE EXCEPTION 'Cannot create a section for a deleted academic year';
    END IF;

    RETURN NEW;

END;
$$;

-- Validate relationships before inserting or updating
CREATE TRIGGER trg_validate_section_tenant
BEFORE INSERT OR UPDATE OF tenant_id, class_id, academic_year_id
ON public.sections
FOR EACH ROW
EXECUTE FUNCTION public.validate_section_tenant();

-- ============================================
-- Indexes
-- ============================================

-- Tenant lookup
CREATE INDEX idx_sections_tenant_id
ON public.sections (tenant_id);

-- Class lookup
CREATE INDEX idx_sections_class_id
ON public.sections (class_id);

-- Academic year lookup
CREATE INDEX idx_sections_academic_year_id
ON public.sections (academic_year_id);

-- Section ordering
CREATE INDEX idx_sections_display_order
ON public.sections (tenant_id, academic_year_id, display_order);

-- Section status lookup
CREATE INDEX idx_sections_status
ON public.sections (tenant_id, status);

-- Recycle Bin lookup
CREATE INDEX idx_sections_deleted
ON public.sections (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 011
-- ============================================
