
CREATE TABLE public.two_factor_backup_codes (
    backup_code_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    two_factor_id UUID NOT NULL,
    user_id UUID NOT NULL,

    code_hash TEXT NOT NULL,

    is_used BOOLEAN NOT NULL DEFAULT FALSE,
    used_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_backup_codes_two_factor_user
        FOREIGN KEY (two_factor_id, user_id)
        REFERENCES public.user_two_factor_auth (two_factor_id, user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_two_factor_backup_code
        UNIQUE (two_factor_id, code_hash),

    CONSTRAINT chk_backup_code_hash
        CHECK (
            length(trim(code_hash)) >= 20
        ),

    CONSTRAINT chk_backup_code_usage
        CHECK (
            (is_used = FALSE AND used_at IS NULL)
            OR
            (is_used = TRUE AND used_at IS NOT NULL)
        )
);

-- Validate ownership and prevent modification or reuse of backup codes.

CREATE OR REPLACE FUNCTION public.validate_two_factor_backup_code()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_is_enabled BOOLEAN;
    v_is_verified BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Two-factor backup codes cannot be deleted';
    END IF;

    IF TG_OP = 'INSERT' THEN
        SELECT is_enabled, is_verified
        INTO v_is_enabled, v_is_verified
        FROM public.user_two_factor_auth
        WHERE two_factor_id = NEW.two_factor_id
          AND user_id = NEW.user_id
        FOR KEY SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Two-factor authentication record does not exist for this user';
        END IF;

        IF v_is_enabled IS NOT TRUE OR v_is_verified IS NOT TRUE THEN
            RAISE EXCEPTION
                'Backup codes can only be created for enabled and verified two-factor authentication';
        END IF;

        RETURN NEW;
    END IF;

    -- Backup code ownership and hash must never change.
    IF NEW.two_factor_id IS DISTINCT FROM OLD.two_factor_id
       OR NEW.user_id IS DISTINCT FROM OLD.user_id
       OR NEW.code_hash IS DISTINCT FROM OLD.code_hash
       OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
        RAISE EXCEPTION
            'Backup code identity and hash are immutable';
    END IF;

    -- A used backup code cannot be reset or modified.
    IF OLD.is_used = TRUE THEN
        RAISE EXCEPTION
            'A used backup code cannot be modified or reused';
    END IF;

    -- Only allow the one-way transition from unused to used.
    IF NEW.is_used = FALSE AND NEW.used_at IS NOT NULL THEN
        RAISE EXCEPTION
            'Unused backup code cannot have a used timestamp';
    END IF;

    IF NEW.is_used = TRUE AND NEW.used_at IS NULL THEN
        RAISE EXCEPTION
            'Used backup code must have a used timestamp';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_two_factor_backup_code
BEFORE INSERT OR UPDATE OR DELETE
ON public.two_factor_backup_codes
FOR EACH ROW
EXECUTE FUNCTION public.validate_two_factor_backup_code();

-- Indexes

CREATE INDEX idx_backup_codes_user
    ON public.two_factor_backup_codes(user_id);

CREATE INDEX idx_backup_codes_two_factor
    ON public.two_factor_backup_codes(two_factor_id);

CREATE INDEX idx_backup_codes_unused
    ON public.two_factor_backup_codes(two_factor_id)
    WHERE is_used = FALSE;

-- Enable Row Level Security.

ALTER TABLE public.two_factor_backup_codes
ENABLE ROW LEVEL SECURITY;
