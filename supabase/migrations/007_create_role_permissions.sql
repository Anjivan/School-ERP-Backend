
-- ============================================
-- Migration 007: Create Role Permissions Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.role_permissions (

    -- Primary identification
    role_permission_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Role relationship
    role_id UUID NOT NULL,

    CONSTRAINT fk_role_permissions_role
        FOREIGN KEY (role_id)
        REFERENCES public.roles(role_id)
        ON DELETE RESTRICT,

    -- Permission relationship
    permission_id UUID NOT NULL,

    CONSTRAINT fk_role_permissions_permission
        FOREIGN KEY (permission_id)
        REFERENCES public.permissions(permission_id)
        ON DELETE RESTRICT,

    -- Prevent duplicate role-permission assignments,
    -- including soft-deleted assignments
    CONSTRAINT uq_role_permissions_role_permission
        UNIQUE (role_id, permission_id),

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
    CONSTRAINT chk_role_permissions_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- Index for role-based permission lookup
CREATE INDEX idx_role_permissions_role_id
ON public.role_permissions (role_id);

-- Index for permission-based role lookup
CREATE INDEX idx_role_permissions_permission_id
ON public.role_permissions (permission_id);

-- Index for deleted role permissions / Recycle Bin
CREATE INDEX idx_role_permissions_deleted
ON public.role_permissions (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 007
-- ============================================
