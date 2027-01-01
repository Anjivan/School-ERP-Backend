
-- ============================================================
-- Migration 003: Create User Accounts Table
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================

CREATE TABLE public.user_accounts (

    user_id UUID PRIMARY KEY,

    CONSTRAINT fk_user_accounts_auth
        FOREIGN KEY (user_id)
        REFERENCES auth.users(id)
        ON DELETE RESTRICT,

    full_name VARCHAR(255) NOT NULL,

    phone VARCHAR(20),

    account_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            account_status IN (
                'active',
                'inactive',
                'suspended'
            )
        ),

    -- Compatibility field used by security migrations.
    -- Always derived from account_status.
    is_active BOOLEAN
        GENERATED ALWAYS AS (account_status = 'active') STORED,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    CONSTRAINT chk_user_accounts_full_name
        CHECK (BTRIM(full_name) <> ''),

    CONSTRAINT chk_user_accounts_deletion_status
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
            )
        ),

    CONSTRAINT fk_user_accounts_created_by
        FOREIGN KEY (created_by)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_user_accounts_updated_by
        FOREIGN KEY (updated_by)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_user_accounts_deleted_by
        FOREIGN KEY (deleted_by)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT
);

CREATE INDEX idx_user_accounts_active_status
    ON public.user_accounts(account_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_user_accounts_deleted
    ON public.user_accounts(deleted_at DESC)
    WHERE is_deleted = TRUE;

CREATE INDEX idx_user_accounts_created_at
    ON public.user_accounts(created_at DESC);

CREATE TRIGGER trg_user_accounts_updated_at
BEFORE UPDATE ON public.user_accounts
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

ALTER TABLE public.user_accounts
ENABLE ROW LEVEL SECURITY;
