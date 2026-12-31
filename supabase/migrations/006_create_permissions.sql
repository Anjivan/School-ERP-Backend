
-- ============================================
-- Migration 006: Create Permissions Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.permissions (

    -- Primary identification
    permission_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Permission identification
    permission_code VARCHAR(150) NOT NULL UNIQUE,

    -- Permission information
    permission_name VARCHAR(150) NOT NULL,
    module_code VARCHAR(100) NOT NULL,
    module_name VARCHAR(100) NOT NULL,
    description TEXT,

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Deletion consistency
    CONSTRAINT chk_permissions_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- Index for module-based permission lookup
CREATE INDEX idx_permissions_module_code
ON public.permissions (module_code);

-- Index for module name lookup
CREATE INDEX idx_permissions_module_name
ON public.permissions (module_name);

-- Index for deleted permissions / Recycle Bin
CREATE INDEX idx_permissions_deleted
ON public.permissions (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 006
-- ============================================
