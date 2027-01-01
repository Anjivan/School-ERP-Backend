
-- ============================================
-- Migration 009: Create Academic Years Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.academic_years (
    academic_year_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    academic_year_name VARCHAR(50) NOT NULL,

    start_date DATE NOT NULL,
    end_date DATE NOT NULL,

    status VARCHAR(20) NOT NULL DEFAULT 'upcoming',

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

    CONSTRAINT chk_academic_year_name
        CHECK (btrim(academic_year_name) <> ''),

    CONSTRAINT chk_academic_year_dates
        CHECK (end_date > start_date),

    CONSTRAINT chk_academic_year_status
        CHECK (status IN ('upcoming', 'active', 'completed')),

    CONSTRAINT chk_academic_years_deletion_status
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

    -- Retain unique names even after soft deletion.
    -- Restore an existing year instead of duplicating it.
    CONSTRAINT uq_academic_years_tenant_name
        UNIQUE (tenant_id, academic_year_name)
);

-- Tenant lookup
CREATE INDEX idx_academic_years_tenant_id
    ON public.academic_years (tenant_id);

-- Status lookup
CREATE INDEX idx_academic_years_status
    ON public.academic_years (tenant_id, status)
    WHERE is_deleted = FALSE;

-- Only one active academic year per school
CREATE UNIQUE INDEX uq_academic_years_one_active
    ON public.academic_years (tenant_id)
    WHERE status = 'active'
      AND is_deleted = FALSE;

-- Recycle Bin lookup
CREATE INDEX idx_academic_years_deleted
    ON public.academic_years (deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_academic_years_updated_at
BEFORE UPDATE ON public.academic_years
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.academic_years ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 009
-- ============================================
