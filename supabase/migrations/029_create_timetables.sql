
-- ============================================
-- Migration 029: Timetables
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.timetables (
    timetable_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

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

    timetable_name VARCHAR(150) NOT NULL,
    description TEXT,

    effective_from DATE NOT NULL,
    effective_to DATE,

    timetable_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            timetable_status IN ('draft', 'published', 'archived')
        ),

    version_number INTEGER NOT NULL DEFAULT 1,

    published_at TIMESTAMPTZ,
    published_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_timetables_name
        CHECK (btrim(timetable_name) <> ''),

    CONSTRAINT chk_timetables_version
        CHECK (version_number > 0),

    CONSTRAINT chk_timetables_effective_dates
        CHECK (
            effective_to IS NULL
            OR effective_to >= effective_from
        ),

    CONSTRAINT chk_timetables_publishing
        CHECK (
            (
                timetable_status = 'published'
                AND published_at IS NOT NULL
                AND published_by IS NOT NULL
            )
            OR
            (
                timetable_status <> 'published'
                AND published_at IS NULL
                AND published_by IS NULL
            )
        ),

    CONSTRAINT chk_timetables_deletion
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

    CONSTRAINT uq_timetable_version
        UNIQUE (
            tenant_id,
            academic_year_id,
            section_id,
            version_number
        )
);

-- ============================================
-- Relationship Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_timetable()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant UUID;
    v_deleted BOOLEAN;
    v_section_class UUID;
    v_section_year UUID;
BEGIN
    SELECT tenant_id, is_deleted
    INTO v_tenant, v_deleted
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id
    FOR SHARE;

    IF NOT FOUND OR v_tenant <> NEW.tenant_id OR v_deleted THEN
        RAISE EXCEPTION 'Invalid academic year for this school';
    END IF;

    SELECT tenant_id, is_deleted
    INTO v_tenant, v_deleted
    FROM public.classes
    WHERE class_id = NEW.class_id
    FOR SHARE;

    IF NOT FOUND OR v_tenant <> NEW.tenant_id OR v_deleted THEN
        RAISE EXCEPTION 'Invalid class for this school';
    END IF;

    SELECT tenant_id, class_id, academic_year_id, is_deleted
    INTO v_tenant, v_section_class, v_section_year, v_deleted
    FROM public.sections
    WHERE section_id = NEW.section_id
    FOR SHARE;

    IF NOT FOUND OR v_tenant <> NEW.tenant_id OR v_deleted THEN
        RAISE EXCEPTION 'Invalid section for this school';
    END IF;

    IF v_section_class <> NEW.class_id THEN
        RAISE EXCEPTION 'Section does not belong to the selected class';
    END IF;

    IF v_section_year <> NEW.academic_year_id THEN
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

CREATE INDEX idx_timetables_tenant
    ON public.timetables (tenant_id);

CREATE INDEX idx_timetables_academic_year
    ON public.timetables (academic_year_id);

CREATE INDEX idx_timetables_class
    ON public.timetables (class_id);

CREATE INDEX idx_timetables_section
    ON public.timetables (section_id);

CREATE INDEX idx_timetables_status
    ON public.timetables (tenant_id, timetable_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_timetables_effective_dates
    ON public.timetables
    (tenant_id, effective_from, effective_to)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_timetables_deleted
    ON public.timetables (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_timetables_updated_at
BEFORE UPDATE ON public.timetables
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.timetables ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 029
-- ============================================
