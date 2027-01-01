
-- ============================================
-- Migration 033: Examination Class Sections
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examination_class_sections (
    examination_class_section_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    examination_id UUID NOT NULL
        REFERENCES public.examinations(examination_id)
        ON DELETE RESTRICT,

    class_id UUID NOT NULL
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    section_id UUID NOT NULL
        REFERENCES public.sections(section_id)
        ON DELETE RESTRICT,

    participation_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (participation_status IN ('active', 'inactive')),

    remarks TEXT,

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

    CONSTRAINT uq_examination_class_sections
        UNIQUE (examination_id, section_id),

    CONSTRAINT chk_examination_class_sections_deletion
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

CREATE OR REPLACE FUNCTION public.validate_examination_class_section()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant UUID;
    v_year UUID;
    v_deleted BOOLEAN;
    v_class UUID;
BEGIN
    SELECT tenant_id, academic_year_id, is_deleted
    INTO v_tenant, v_year, v_deleted
    FROM public.examinations
    WHERE examination_id = NEW.examination_id
    FOR SHARE;

    IF NOT FOUND OR v_tenant <> NEW.tenant_id OR v_deleted THEN
        RAISE EXCEPTION 'Invalid examination for this school';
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
    INTO v_tenant, v_class, v_year, v_deleted
    FROM public.sections
    WHERE section_id = NEW.section_id
    FOR SHARE;

    IF NOT FOUND OR v_tenant <> NEW.tenant_id OR v_deleted THEN
        RAISE EXCEPTION 'Invalid section for this school';
    END IF;

    IF v_class <> NEW.class_id THEN
        RAISE EXCEPTION 'Section does not belong to the selected class';
    END IF;

    -- Check section academic year against examination academic year.
    IF v_year <> (
        SELECT academic_year_id
        FROM public.examinations
        WHERE examination_id = NEW.examination_id
    ) THEN
        RAISE EXCEPTION 'Section does not belong to the examination academic year';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_examination_class_section
BEFORE INSERT OR UPDATE OF
    tenant_id,
    examination_id,
    class_id,
    section_id
ON public.examination_class_sections
FOR EACH ROW
EXECUTE FUNCTION public.validate_examination_class_section();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_examination_class_sections_tenant
    ON public.examination_class_sections (tenant_id);

CREATE INDEX idx_examination_class_sections_exam
    ON public.examination_class_sections (examination_id);

CREATE INDEX idx_examination_class_sections_class
    ON public.examination_class_sections (class_id);

CREATE INDEX idx_examination_class_sections_section
    ON public.examination_class_sections (section_id);

CREATE INDEX idx_examination_class_sections_status
    ON public.examination_class_sections
    (tenant_id, participation_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_examination_class_sections_deleted
    ON public.examination_class_sections (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_examination_class_sections_updated_at
BEFORE UPDATE ON public.examination_class_sections
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.examination_class_sections ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 033
-- ============================================
