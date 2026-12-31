
-- ============================================
-- Migration 029: Create Timetables
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.timetables (

    -- Primary identification
    timetable_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_timetables_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Academic year relationship
    academic_year_id UUID NOT NULL,

    CONSTRAINT fk_timetables_academic_year
        FOREIGN KEY (academic_year_id)
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    -- Class relationship
    class_id UUID NOT NULL,

    CONSTRAINT fk_timetables_class
        FOREIGN KEY (class_id)
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    -- Section relationship
    section_id UUID NOT NULL,

    CONSTRAINT fk_timetables_section
        FOREIGN KEY (section_id)
        REFERENCES public.sections(section_id)
        ON DELETE RESTRICT,

    -- Timetable information
    timetable_name VARCHAR(150) NOT NULL,

    description TEXT,

    -- Timetable validity
    effective_from DATE NOT NULL,
    effective_to DATE,

    -- Timetable status
    timetable_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            timetable_status IN (
                'draft',
                'published',
                'archived'
            )
        ),

    -- Version number
    version_number INTEGER NOT NULL DEFAULT 1,

    -- Publishing information
    published_at TIMESTAMPTZ,
    published_by UUID,

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Version validation
    CONSTRAINT chk_timetables_version
        CHECK (version_number > 0),

    -- Effective date validation
    CONSTRAINT chk_timetables_effective_dates
        CHECK (
            effective_to IS NULL
            OR effective_to >= effective_from
        ),

    -- Publishing consistency
    CONSTRAINT chk_timetables_publishing
        CHECK (
            timetable_status <> 'published'
            OR (
                published_at IS NOT NULL
                AND published_by IS NOT NULL
            )
        ),

    -- Deletion consistency
    CONSTRAINT chk_timetables_deletion_status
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

CREATE OR REPLACE FUNCTION public.validate_timetable()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    academic_tenant_id UUID;
    academic_deleted BOOLEAN;

    class_tenant_id UUID;
    class_deleted BOOLEAN;

    section_tenant_id UUID;
    section_class_id UUID;
    section_academic_year_id UUID;
    section_deleted BOOLEAN;
BEGIN

    -- Validate academic year
    SELECT tenant_id, is_deleted
    INTO academic_tenant_id, academic_deleted
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Academic year does not exist';
    END IF;

    IF academic_tenant_id <> NEW.tenant_id
        OR academic_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid academic year for this school';
    END IF;

    -- Validate class
    SELECT tenant_id, is_deleted
    INTO class_tenant_id, class_deleted
    FROM public.classes
    WHERE class_id = NEW.class_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Class does not exist';
    END IF;

    IF class_tenant_id <> NEW.tenant_id
        OR class_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid class for this school';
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

    IF section_tenant_id <> NEW.tenant_id
        OR section_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid section for this school';
    END IF;

    IF section_class_id <> NEW.class_id THEN
        RAISE EXCEPTION 'Section does not belong to the selected class';
    END IF;

    IF section_academic_year_id <> NEW.academic_year_id THEN
        RAISE EXCEPTION 'Section does not belong to the selected academic year';
    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_validate_timetable
BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    class_id,
    section_id
ON public.timetables
FOR EACH ROW
EXECUTE FUNCTION public.validate_timetable();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_timetables_tenant_id
ON public.timetables (tenant_id);

CREATE INDEX idx_timetables_academic_year_id
ON public.timetables (academic_year_id);

CREATE INDEX idx_timetables_class_id
ON public.timetables (class_id);

CREATE INDEX idx_timetables_section_id
ON public.timetables (section_id);

CREATE INDEX idx_timetables_status
ON public.timetables (tenant_id, timetable_status);

CREATE INDEX idx_timetables_effective_dates
ON public.timetables (tenant_id, effective_from, effective_to);

CREATE INDEX idx_timetables_deleted
ON public.timetables (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 029
-- ============================================
