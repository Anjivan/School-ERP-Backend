
-- ============================================
-- Migration 032: Examinations
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examinations (
    examination_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    examination_type_id UUID NOT NULL
        REFERENCES public.examination_types(examination_type_id)
        ON DELETE RESTRICT,

    examination_code VARCHAR(50) NOT NULL,
    examination_name VARCHAR(150) NOT NULL,

    description TEXT,

    start_date DATE NOT NULL,
    end_date DATE NOT NULL,

    examination_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            examination_status IN (
                'draft',
                'scheduled',
                'ongoing',
                'completed',
                'cancelled'
            )
        ),

    results_published BOOLEAN NOT NULL DEFAULT FALSE,
    results_published_at TIMESTAMPTZ,
    results_published_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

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

    CONSTRAINT uq_examinations_tenant_code
        UNIQUE (tenant_id, examination_code),

    CONSTRAINT chk_examinations_code
        CHECK (
            btrim(examination_code) <> ''
            AND examination_code = btrim(examination_code)
        ),

    CONSTRAINT chk_examinations_name
        CHECK (btrim(examination_name) <> ''),

    CONSTRAINT chk_examinations_dates
        CHECK (end_date >= start_date),

    CONSTRAINT chk_examinations_result_publication
        CHECK (
            (
                results_published = FALSE
                AND results_published_at IS NULL
                AND results_published_by IS NULL
            )
            OR
            (
                results_published = TRUE
                AND results_published_at IS NOT NULL
                AND results_published_by IS NOT NULL
            )
        ),

    CONSTRAINT chk_examinations_deletion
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

CREATE OR REPLACE FUNCTION public.validate_examination()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant UUID;
    v_deleted BOOLEAN;
    v_status VARCHAR(20);
BEGIN
    SELECT tenant_id, is_deleted
    INTO v_tenant, v_deleted
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id
    FOR SHARE;

    IF NOT FOUND OR v_tenant <> NEW.tenant_id OR v_deleted THEN
        RAISE EXCEPTION 'Invalid academic year for this school';
    END IF;

    SELECT tenant_id, is_deleted, status
    INTO v_tenant, v_deleted, v_status
    FROM public.examination_types
    WHERE examination_type_id = NEW.examination_type_id
    FOR SHARE;

    IF NOT FOUND OR v_tenant <> NEW.tenant_id
       OR v_deleted OR v_status <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive examination type';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_examination
BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    examination_type_id
ON public.examinations
FOR EACH ROW
EXECUTE FUNCTION public.validate_examination();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_examinations_tenant
    ON public.examinations (tenant_id);

CREATE INDEX idx_examinations_academic_year
    ON public.examinations (academic_year_id);

CREATE INDEX idx_examinations_type
    ON public.examinations (examination_type_id);

CREATE INDEX idx_examinations_start_date
    ON public.examinations (tenant_id, start_date);

CREATE INDEX idx_examinations_status
    ON public.examinations (tenant_id, examination_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_examinations_deleted
    ON public.examinations (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

CREATE INDEX idx_examinations_results_published
    ON public.examinations (tenant_id, results_published)
    WHERE is_deleted = FALSE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_examinations_updated_at
BEFORE UPDATE ON public.examinations
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.examinations ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 032
-- ============================================
