
-- ============================================
-- Migration 016: Create Guardians Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.guardians (
    guardian_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    user_id UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    first_name VARCHAR(100) NOT NULL,
    middle_name VARCHAR(100),
    last_name VARCHAR(100),

    phone VARCHAR(20) NOT NULL,
    alternate_phone VARCHAR(20),
    email VARCHAR(255),

    occupation VARCHAR(150),

    address TEXT,
    city VARCHAR(100),
    state VARCHAR(100),
    country VARCHAR(100) NOT NULL DEFAULT 'India',
    postal_code VARCHAR(20),

    status VARCHAR(20) NOT NULL DEFAULT 'active',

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

    CONSTRAINT chk_guardians_first_name
        CHECK (btrim(first_name) <> ''),

    CONSTRAINT chk_guardians_middle_name
        CHECK (
            middle_name IS NULL
            OR btrim(middle_name) <> ''
        ),

    CONSTRAINT chk_guardians_last_name
        CHECK (
            last_name IS NULL
            OR btrim(last_name) <> ''
        ),

    CONSTRAINT chk_guardians_phone
        CHECK (btrim(phone) <> ''),

    CONSTRAINT chk_guardians_alternate_phone
        CHECK (
            alternate_phone IS NULL
            OR btrim(alternate_phone) <> ''
        ),

    CONSTRAINT chk_guardians_email
        CHECK (
            email IS NULL
            OR (
                btrim(email) <> ''
                AND email = btrim(email)
                AND email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'
            )
        ),

    CONSTRAINT chk_guardians_country
        CHECK (btrim(country) <> ''),

    CONSTRAINT chk_guardians_status
        CHECK (status IN ('active', 'inactive')),

    CONSTRAINT chk_guardians_deletion_status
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

    -- Retain unique account linkage after soft deletion.
    CONSTRAINT uq_guardians_tenant_user
        UNIQUE (tenant_id, user_id)
);

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_guardians_tenant_id
    ON public.guardians (tenant_id);

CREATE INDEX idx_guardians_name
    ON public.guardians (tenant_id, last_name, first_name);

CREATE INDEX idx_guardians_phone
    ON public.guardians (tenant_id, phone);

CREATE INDEX idx_guardians_email
    ON public.guardians (tenant_id, email)
    WHERE email IS NOT NULL;

CREATE INDEX idx_guardians_user_id
    ON public.guardians (user_id)
    WHERE user_id IS NOT NULL;

CREATE INDEX idx_guardians_status
    ON public.guardians (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_guardians_deleted
    ON public.guardians (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_guardians_updated_at
BEFORE UPDATE ON public.guardians
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.guardians ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 016
-- ============================================
