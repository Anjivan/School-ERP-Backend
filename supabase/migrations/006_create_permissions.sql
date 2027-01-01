
-- ============================================
-- Migration 006: Create Permissions Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.permissions (
    permission_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Permission identification
    permission_code VARCHAR(150) NOT NULL UNIQUE,
    permission_name VARCHAR(150) NOT NULL,
    module_code VARCHAR(100) NOT NULL,
    module_name VARCHAR(100) NOT NULL,
    description TEXT,

    -- Audit information
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES public.user_accounts(user_id) ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID REFERENCES public.user_accounts(user_id) ON DELETE RESTRICT,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID REFERENCES public.user_accounts(user_id) ON DELETE RESTRICT,

    CONSTRAINT chk_permissions_code_not_empty
        CHECK (btrim(permission_code) <> ''),

    CONSTRAINT chk_permissions_name_not_empty
        CHECK (btrim(permission_name) <> ''),

    CONSTRAINT chk_permissions_module_code_not_empty
        CHECK (btrim(module_code) <> ''),

    CONSTRAINT chk_permissions_module_name_not_empty
        CHECK (btrim(module_name) <> ''),

    CONSTRAINT chk_permissions_deletion_status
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

-- Module lookup indexes
CREATE INDEX idx_permissions_module_code
    ON public.permissions (module_code);

CREATE INDEX idx_permissions_module_name
    ON public.permissions (module_name);

-- Recycle Bin lookup
CREATE INDEX idx_permissions_deleted
    ON public.permissions (deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_permissions_updated_at
BEFORE UPDATE ON public.permissions
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.permissions ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 006
-- ============================================
