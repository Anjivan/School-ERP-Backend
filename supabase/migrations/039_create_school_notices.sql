
-- ============================================
-- Migration 039: School Notices
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.school_notices (
    notice_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    academic_year_id UUID
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    notice_title VARCHAR(200) NOT NULL,
    notice_description TEXT NOT NULL,

    notice_scope VARCHAR(20) NOT NULL DEFAULT 'school'
        CHECK (notice_scope IN ('school', 'class', 'section')),

    class_id UUID
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    section_id UUID
        REFERENCES public.sections(section_id)
        ON DELETE RESTRICT,

    publication_date DATE NOT NULL DEFAULT CURRENT_DATE,
    expiry_date DATE,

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

    CONSTRAINT chk_notice_title
        CHECK (BTRIM(notice_title) <> ''),

    CONSTRAINT chk_notice_description
        CHECK (BTRIM(notice_description) <> ''),

    CONSTRAINT chk_notice_scope
        CHECK (
            (
                notice_scope = 'school'
                AND class_id IS NULL
                AND section_id IS NULL
            )
            OR
            (
                notice_scope = 'class'
                AND class_id IS NOT NULL
                AND section_id IS NULL
            )
            OR
            (
                notice_scope = 'section'
                AND class_id IS NOT NULL
                AND section_id IS NOT NULL
            )
        ),

    CONSTRAINT chk_notice_expiry_date
        CHECK (
            expiry_date IS NULL
            OR expiry_date >= publication_date
        ),

    CONSTRAINT chk_notice_publication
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

    CONSTRAINT chk_notice_deletion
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
-- Validate Notice Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_school_notice()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant UUID;
    v_class UUID;
    v_year UUID;
    v_status VARCHAR(20);
BEGIN
    -- Validate optional academic year.
    IF NEW.academic_year_id IS NOT NULL THEN
        SELECT tenant_id, status
        INTO v_tenant, v_status
        FROM public.academic_years
        WHERE academic_year_id = NEW.academic_year_id
          AND is_deleted = FALSE
        FOR SHARE;

        IF NOT FOUND OR v_tenant <> NEW.tenant_id THEN
            RAISE EXCEPTION 'Invalid academic year for this school';
        END IF;
    END IF;

    -- Validate class when supplied.
    IF NEW.class_id IS NOT NULL THEN
        SELECT tenant_id, status
        INTO v_tenant, v_status
        FROM public.classes
        WHERE class_id = NEW.class_id
          AND is_deleted = FALSE
        FOR SHARE;

        IF NOT FOUND
            OR v_tenant <> NEW.tenant_id
            OR v_status <> 'active' THEN
            RAISE EXCEPTION 'Invalid or inactive class';
        END IF;
    END IF;

    -- Validate section when supplied.
    IF NEW.section_id IS NOT NULL THEN
        SELECT tenant_id, class_id, academic_year_id, status
        INTO v_tenant, v_class, v_year, v_status
        FROM public.sections
        WHERE section_id = NEW.section_id
          AND is_deleted = FALSE
        FOR SHARE;

        IF NOT FOUND
            OR v_tenant <> NEW.tenant_id
            OR v_status <> 'active' THEN
            RAISE EXCEPTION 'Invalid or inactive section';
        END IF;

        IF v_class <> NEW.class_id THEN
            RAISE EXCEPTION
                'Section does not belong to the selected class';
        END IF;

        IF NEW.academic_year_id IS NOT NULL
            AND v_year <> NEW.academic_year_id THEN
            RAISE EXCEPTION
                'Section does not belong to the selected academic year';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_school_notice
BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    class_id,
    section_id
ON public.school_notices
FOR EACH ROW
EXECUTE FUNCTION public.validate_school_notice();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_school_notices_tenant
    ON public.school_notices (tenant_id);

CREATE INDEX idx_school_notices_academic_year
    ON public.school_notices (academic_year_id);

CREATE INDEX idx_school_notices_class
    ON public.school_notices (class_id);

CREATE INDEX idx_school_notices_section
    ON public.school_notices (section_id);

CREATE INDEX idx_school_notices_publication_date
    ON public.school_notices (tenant_id, publication_date)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_school_notices_status
    ON public.school_notices (tenant_id, publication_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_school_notices_deleted
    ON public.school_notices (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_school_notices_updated_at
BEFORE UPDATE ON public.school_notices
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.school_notices ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 039
-- ============================================
