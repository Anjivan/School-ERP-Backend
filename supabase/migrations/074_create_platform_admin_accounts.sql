
-- ============================================================
-- Migration 073: Platform Administrator Accounts
-- Vision Reality Multi-Tenant White-Label School ERP
-- ============================================================
--
-- Purpose:
-- Creates a separate identity record for platform administrators.
--
-- Important:
-- 1. Platform administrators are NOT school memberships.
-- 2. Platform administrators are NOT assigned school roles.
-- 3. Authentication is linked to Supabase auth.users.
-- 4. Platform permissions will be managed by migrations 074-077.
-- 5. Initial founder accounts must be created through a
--    controlled backend bootstrap process.
-- 6. No public platform-admin registration is permitted.
--
-- ============================================================

CREATE TABLE public.platform_admin_accounts (

    -- Same identity as Supabase Auth.
    platform_admin_id UUID PRIMARY KEY,

    CONSTRAINT fk_platform_admin_auth_user
        FOREIGN KEY (platform_admin_id)
        REFERENCES auth.users(id)
        ON DELETE RESTRICT,

    -- Administrator profile.
    full_name VARCHAR(255) NOT NULL,

    -- Account status.
    account_status VARCHAR(20) NOT NULL DEFAULT 'active',

    CONSTRAINT chk_platform_admin_account_status
        CHECK (
            account_status IN (
                'active',
                'inactive',
                'suspended'
            )
        ),

    -- Account lifecycle.
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion.
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Validation.
    CONSTRAINT chk_platform_admin_full_name
        CHECK (BTRIM(full_name) <> ''),

    CONSTRAINT chk_platform_admin_deletion_status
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

    -- Audit actor references.
    CONSTRAINT fk_platform_admin_created_by
        FOREIGN KEY (created_by)
        REFERENCES auth.users(id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_platform_admin_updated_by
        FOREIGN KEY (updated_by)
        REFERENCES auth.users(id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_platform_admin_deleted_by
        FOREIGN KEY (deleted_by)
        REFERENCES auth.users(id)
        ON DELETE RESTRICT
);

-- ============================================================
-- Indexes
-- ============================================================

CREATE INDEX idx_platform_admin_accounts_status
    ON public.platform_admin_accounts (account_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_platform_admin_accounts_deleted
    ON public.platform_admin_accounts (deleted_at DESC)
    WHERE is_deleted = TRUE;

CREATE INDEX idx_platform_admin_accounts_created_at
    ON public.platform_admin_accounts (created_at DESC);

-- ============================================================
-- Automatic updated_at handling
-- Reuses the function created in Migration 001.
-- ============================================================

CREATE TRIGGER trg_platform_admin_accounts_updated_at
BEFORE UPDATE ON public.platform_admin_accounts
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================================
-- Row Level Security
-- Policies will be added after platform authorization
-- helpers have been created.
-- ============================================================

ALTER TABLE public.platform_admin_accounts
ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- End of Migration 073
-- ============================================================
