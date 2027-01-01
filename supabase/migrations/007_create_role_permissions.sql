
-- ============================================
-- Migration 007: Create Role Permissions Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.role_permissions (
    role_permission_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    role_id UUID NOT NULL
        REFERENCES public.roles(role_id)
        ON DELETE RESTRICT,

    permission_id UUID NOT NULL
        REFERENCES public.permissions(permission_id)
        ON DELETE RESTRICT,

    -- One assignment per role and permission.
    -- Restore an existing deleted assignment instead
    -- of inserting a duplicate.
    CONSTRAINT uq_role_permissions_role_permission
        UNIQUE (role_id, permission_id),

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

    CONSTRAINT chk_role_permissions_deletion_status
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

-- Role lookup
CREATE INDEX idx_role_permissions_role_id
    ON public.role_permissions (role_id);

-- Permission lookup
CREATE INDEX idx_role_permissions_permission_id
    ON public.role_permissions (permission_id);

-- Active role-permission lookup
CREATE INDEX idx_role_permissions_active
    ON public.role_permissions (role_id, permission_id)
    WHERE is_deleted = FALSE;

-- Recycle Bin lookup
CREATE INDEX idx_role_permissions_deleted
    ON public.role_permissions (deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_role_permissions_updated_at
BEFORE UPDATE ON public.role_permissions
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.role_permissions ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 007
-- ============================================
