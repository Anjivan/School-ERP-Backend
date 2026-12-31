
-- ============================================
-- Migration 031: Create Examination Types
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examination_types (

    -- Primary identification
    examination_type_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_examination_types_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Examination type information
    examination_type_code VARCHAR(50) NOT NULL,
    examination_type_name VARCHAR(150) NOT NULL,

    description TEXT,

    -- Examination classification
    examination_category VARCHAR(30) NOT NULL DEFAULT 'academic'
        CHECK (
            examination_category IN (
                'academic',
                'practical',
                'oral',
                'project',
                'other'
            )
        ),

    -- Display ordering
    display_order INTEGER NOT NULL DEFAULT 0,

    -- Status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN (
                'active',
                'inactive'
            )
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

    -- Unique examination type code per school
    CONSTRAINT uq_examination_types_tenant_code
        UNIQUE (tenant_id, examination_type_code),

    -- Deletion consistency
    CONSTRAINT chk_examination_types_deletion_status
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

CREATE INDEX idx_examination_types_tenant_id
ON public.examination_types (tenant_id);

CREATE INDEX idx_examination_types_name
ON public.examination_types (tenant_id, examination_type_name);

CREATE INDEX idx_examination_types_category
ON public.examination_types (tenant_id, examination_category);

CREATE INDEX idx_examination_types_status
ON public.examination_types (tenant_id, status);

CREATE INDEX idx_examination_types_display_order
ON public.examination_types (tenant_id, display_order);

CREATE INDEX idx_examination_types_deleted
ON public.examination_types (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 031
-- ============================================
