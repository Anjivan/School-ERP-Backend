
-- ============================================
-- Migration 022: Create Staff Designations Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_designations (

    -- Primary identification
    designation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_staff_designations_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Designation identification
    designation_code VARCHAR(50) NOT NULL,
    designation_name VARCHAR(150) NOT NULL,

    -- Designation information
    description TEXT,

    -- Designation category
    designation_category VARCHAR(30) NOT NULL DEFAULT 'teaching'
        CHECK (
            designation_category IN (
                'teaching',
                'administrative',
                'accounts',
                'support',
                'management',
                'other'
            )
        ),

    -- Display ordering
    display_order INTEGER NOT NULL DEFAULT 0,

    -- Designation status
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

    -- Unique designation code within a school
    CONSTRAINT uq_staff_designations_tenant_code
        UNIQUE (tenant_id, designation_code),

    -- Deletion consistency
    CONSTRAINT chk_staff_designations_deletion_status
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
-- Indexes
-- ============================================

CREATE INDEX idx_staff_designations_tenant_id
ON public.staff_designations (tenant_id);

CREATE INDEX idx_staff_designations_name
ON public.staff_designations (tenant_id, designation_name);

CREATE INDEX idx_staff_designations_category
ON public.staff_designations (tenant_id, designation_category);

CREATE INDEX idx_staff_designations_status
ON public.staff_designations (tenant_id, status);

CREATE INDEX idx_staff_designations_display_order
ON public.staff_designations (tenant_id, display_order);

CREATE INDEX idx_staff_designations_deleted
ON public.staff_designations (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 022
-- ============================================
