
-- ============================================
-- Migration 009: Create Academic Years Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.academic_years (

    -- Primary identification
    academic_year_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_academic_years_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Academic year information
    academic_year_name VARCHAR(50) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,

    -- Academic year status
    status VARCHAR(20) NOT NULL DEFAULT 'upcoming'
        CHECK (
            status IN ('upcoming', 'active', 'completed')
        ),

    -- Only one active academic year per school
    -- is enforced by a partial unique index below.

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Date validation
    CONSTRAINT chk_academic_year_dates
        CHECK (end_date > start_date),

    -- Deletion consistency
    CONSTRAINT chk_academic_years_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        ),

    -- Prevent duplicate academic year names
    -- within the same school, including deleted records.
    CONSTRAINT uq_academic_years_tenant_name
        UNIQUE (tenant_id, academic_year_name)

);

-- Tenant lookup
CREATE INDEX idx_academic_years_tenant_id
ON public.academic_years (tenant_id);

-- Academic year status lookup
CREATE INDEX idx_academic_years_status
ON public.academic_years (tenant_id, status);

-- Only one active academic year per school
CREATE UNIQUE INDEX uq_academic_years_one_active
ON public.academic_years (tenant_id)
WHERE status = 'active'
AND is_deleted = FALSE;

-- Recycle Bin lookup
CREATE INDEX idx_academic_years_deleted
ON public.academic_years (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 009
-- ============================================
