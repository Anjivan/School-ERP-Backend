
-- ============================================
-- Migration 016: Create Guardians Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.guardians (

    -- Primary identification
    guardian_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_guardians_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Optional ERP user account
    user_id UUID,

    CONSTRAINT fk_guardians_user
        FOREIGN KEY (user_id)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- Guardian personal information
    first_name VARCHAR(100) NOT NULL,
    middle_name VARCHAR(100),
    last_name VARCHAR(100),

    -- Contact information
    phone VARCHAR(20) NOT NULL,
    alternate_phone VARCHAR(20),
    email VARCHAR(255),

    -- Additional information
    occupation VARCHAR(150),
    address TEXT,
    city VARCHAR(100),
    state VARCHAR(100),
    country VARCHAR(100) NOT NULL DEFAULT 'India',
    postal_code VARCHAR(20),

    -- Guardian status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'inactive')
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

    -- Prevent the same ERP user account from being
    -- registered as multiple guardian records in one school.
    -- Allows one user to be a guardian in different schools.
    CONSTRAINT uq_guardians_tenant_user
        UNIQUE (tenant_id, user_id),

    -- Deletion consistency
    CONSTRAINT chk_guardians_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- ============================================
-- Indexes
-- ============================================

-- Tenant lookup
CREATE INDEX idx_guardians_tenant_id
ON public.guardians (tenant_id);

-- Guardian name lookup
CREATE INDEX idx_guardians_name
ON public.guardians (tenant_id, last_name, first_name);

-- Phone number lookup
CREATE INDEX idx_guardians_phone
ON public.guardians (tenant_id, phone);

-- Email lookup
CREATE INDEX idx_guardians_email
ON public.guardians (tenant_id, email)
WHERE email IS NOT NULL;

-- ERP user account lookup
CREATE INDEX idx_guardians_user_id
ON public.guardians (user_id)
WHERE user_id IS NOT NULL;

-- Guardian status lookup
CREATE INDEX idx_guardians_status
ON public.guardians (tenant_id, status);

-- Recycle Bin lookup
CREATE INDEX idx_guardians_deleted
ON public.guardians (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 016
-- ============================================
