
-- ============================================
-- Migration 062: Password History
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.password_history (
    password_history_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    password_hash TEXT NOT NULL,

    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    change_reason VARCHAR(30) NOT NULL DEFAULT 'user_change'
        CHECK (
            change_reason IN (
                'user_change',
                'admin_reset',
                'security_reset',
                'other'
            )
        ),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_password_history_hash
        CHECK (BTRIM(password_hash) <> '')
);

-- ============================================
-- Validate User Account
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_password_history()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN

    PERFORM 1
    FROM public.user_accounts ua
    WHERE ua.user_id = NEW.user_id
      AND ua.is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Password history user account does not exist or is deleted';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_password_history
BEFORE INSERT ON public.password_history
FOR EACH ROW
EXECUTE FUNCTION public.validate_password_history();

-- ============================================
-- Append-Only Protection
-- ============================================

CREATE OR REPLACE FUNCTION public.prevent_password_history_modification()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION
        'Password history records cannot be updated or deleted';
END;
$$;

CREATE TRIGGER trg_prevent_password_history_update
BEFORE UPDATE ON public.password_history
FOR EACH ROW
EXECUTE FUNCTION public.prevent_password_history_modification();

CREATE TRIGGER trg_prevent_password_history_delete
BEFORE DELETE ON public.password_history
FOR EACH ROW
EXECUTE FUNCTION public.prevent_password_history_modification();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_password_history_user
    ON public.password_history (
        user_id,
        changed_at DESC
    );

CREATE INDEX idx_password_history_reason
    ON public.password_history (
        user_id,
        change_reason,
        changed_at DESC
    );

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.password_history ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.
-- Password hashes must never be readable by ordinary frontend users.
-- Only trusted backend authentication services should access them.

-- ============================================
-- End of Migration 062
-- ============================================
