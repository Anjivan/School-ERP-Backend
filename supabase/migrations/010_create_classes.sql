
-- ============================================
-- Migration 010: Create Classes Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.classes (

    -- Primary identification
    class_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_classes_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Class information
    class_code VARCHAR(50) NOT NULL,
    class_name VARCHAR(100) NOT NULL,
    description TEXT,

    -- Display ordering
    display_order INTEGER NOT NULL DEFAULT 0,

    -- Class status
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

    -- Prevent duplicate class codes within a school,
    -- including soft-deleted records.
    CONSTRAINT uq_classes_tenant_code
        UNIQUE (tenant_id, class_code),

    -- Deletion consistency
    CONSTRAINT chk_classes_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- Tenant lookup
CREATE INDEX idx_classes_tenant_id
ON public.classes (tenant_id);

-- Class ordering within a school
CREATE INDEX idx_classes_display_order
ON public.classes (tenant_id, display_order);

-- Class status lookup
CREATE INDEX idx_classes_status
ON public.classes (tenant_id, status);

-- Recycle Bin lookup
CREATE INDEX idx_classes_deleted
ON public.classes (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 010
-- ============================================
