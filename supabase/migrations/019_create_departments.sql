
-- ============================================
-- Migration 019: Create Departments Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.departments (

    -- Primary identification
    department_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_departments_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Department identification
    department_code VARCHAR(50) NOT NULL,
    department_name VARCHAR(150) NOT NULL,

    -- Department information
    description TEXT,

    -- Department classification
    department_type VARCHAR(30) NOT NULL DEFAULT 'academic'
        CHECK (
            department_type IN (
                'academic',
                'administrative',
                'support',
                'other'
            )
        ),

    -- Display ordering
    display_order INTEGER NOT NULL DEFAULT 0,

    -- Department status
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

    -- Prevent duplicate department codes within a school,
    -- including soft-deleted departments.
    CONSTRAINT uq_departments_tenant_code
        UNIQUE (tenant_id, department_code),

    -- Deletion consistency
    CONSTRAINT chk_departments_deletion_status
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

-- Tenant lookup
CREATE INDEX idx_departments_tenant_id
ON public.departments (tenant_id);

-- Department name lookup
CREATE INDEX idx_departments_name
ON public.departments (tenant_id, department_name);

-- Department type lookup
CREATE INDEX idx_departments_type
ON public.departments (tenant_id, department_type);

-- Department display ordering
CREATE INDEX idx_departments_display_order
ON public.departments (tenant_id, display_order);

-- Department status lookup
CREATE INDEX idx_departments_status
ON public.departments (tenant_id, status);

-- Recycle Bin lookup
CREATE INDEX idx_departments_deleted
ON public.departments (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 019
-- ============================================
