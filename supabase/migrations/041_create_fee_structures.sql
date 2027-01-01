
-- ============================================
-- Migration 041: Fee Structures
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.fee_structures (
    fee_structure_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    class_id UUID NOT NULL
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    structure_code VARCHAR(50) NOT NULL,
    structure_name VARCHAR(150) NOT NULL,

    description TEXT,

    effective_from DATE,
    effective_to DATE,

    structure_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            structure_status IN (
                'draft',
                'active',
                'inactive',
                'archived'
            )
        ),

    created_by UUID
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

    CONSTRAINT uq_fee_structure_code
        UNIQUE (tenant_id, academic_year_id, structure_code),

    CONSTRAINT chk_fee_structure_code
        CHECK (
            structure_code = UPPER(BTRIM(structure_code))
            AND BTRIM(structure_code) <> ''
        ),

    CONSTRAINT chk_fee_structure_name
        CHECK (BTRIM(structure_name) <> ''),

    CONSTRAINT chk_fee_structure_dates
        CHECK (
            effective_to IS NULL
            OR effective_from IS NULL
            OR effective_to >= effective_from
        ),

    CONSTRAINT chk_fee_structure_deletion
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
-- Validate Fee Structure Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_fee_structure()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant UUID;
    v_status VARCHAR(20);
BEGIN
    -- Validate academic year.
    SELECT tenant_id, status
    INTO v_tenant, v_status
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND OR v_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Invalid academic year for this school';
    END IF;

    -- Validate class.
    SELECT tenant_id, status
    INTO v_tenant, v_status
    FROM public.classes
    WHERE class_id = NEW.class_id
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND
        OR v_tenant <> NEW.tenant_id
        OR v_status <> 'active' THEN
        RAISE EXCEPTION
            'Invalid or inactive class for this school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_fee_structure
BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    class_id
ON public.fee_structures
FOR EACH ROW
EXECUTE FUNCTION public.validate_fee_structure();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_fee_structures_tenant
    ON public.fee_structures (tenant_id);

CREATE INDEX idx_fee_structures_academic_year
    ON public.fee_structures (academic_year_id);

CREATE INDEX idx_fee_structures_class
    ON public.fee_structures (class_id);

CREATE INDEX idx_fee_structures_status
    ON public.fee_structures (tenant_id, structure_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_structures_deleted
    ON public.fee_structures (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_fee_structures_updated_at
BEFORE UPDATE ON public.fee_structures
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.fee_structures ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 041
-- ============================================
