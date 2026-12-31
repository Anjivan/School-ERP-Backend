
-- ============================================
-- Migration 003: Create User Accounts Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.user_accounts (

    -- Primary identification
    -- Same UUID as the corresponding Supabase Auth user
    user_id UUID PRIMARY KEY,

    CONSTRAINT fk_user_accounts_auth
        FOREIGN KEY (user_id)
        REFERENCES auth.users(id)
        ON DELETE RESTRICT,

    -- User information
    full_name VARCHAR(255) NOT NULL,
    phone VARCHAR(20),

    -- Account status
    account_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            account_status IN ('active', 'inactive', 'suspended')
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

    -- Deletion consistency
    CONSTRAINT chk_user_accounts_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- Index for account status filtering
CREATE INDEX idx_user_accounts_status
ON public.user_accounts (account_status);

-- Index for deleted accounts / Recycle Bin
CREATE INDEX idx_user_accounts_deleted
ON public.user_accounts (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 003
-- ============================================
