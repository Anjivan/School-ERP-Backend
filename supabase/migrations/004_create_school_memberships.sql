
-- ============================================================
-- Migration 004: Create School Memberships Table
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================

CREATE TABLE public.school_memberships (

    -- Primary identification
    membership_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- User relationship
    user_id UUID NOT NULL,

    CONSTRAINT fk_school_memberships_user
        FOREIGN KEY (user_id)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_school_memberships_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- One membership record per user per school.
    -- Reactivate or restore an existing record when required.
    CONSTRAINT uq_school_memberships_user_tenant
        UNIQUE (user_id, tenant_id),

    -- Membership status
    membership_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            membership_status IN (
                'active',
                'inactive',
                'suspended'
            )
        ),

    -- Membership date
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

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
    CONSTRAINT chk_school_memberships_deletion_status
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

    -- Audit user references
    CONSTRAINT fk_school_memberships_created_by
        FOREIGN KEY (created_by)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_school_memberships_updated_by
        FOREIGN KEY (updated_by)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_school_memberships_deleted_by
        FOREIGN KEY (deleted_by)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT
);

-- ============================================================
-- Indexes
-- ============================================================

CREATE INDEX idx_school_memberships_user_id
    ON public.school_memberships (user_id);

CREATE INDEX idx_school_memberships_tenant_id
    ON public.school_memberships (tenant_id);

CREATE INDEX idx_school_memberships_active
    ON public.school_memberships (tenant_id, user_id)
    WHERE is_deleted = FALSE
      AND membership_status = 'active';

CREATE INDEX idx_school_memberships_status
    ON public.school_memberships (tenant_id, membership_status);

CREATE INDEX idx_school_memberships_deleted
    ON public.school_memberships (deleted_at DESC)
    WHERE is_deleted = TRUE;

-- ============================================================
-- Automatic updated_at handling
-- Reuses the function created in Migration 001.
-- ============================================================

CREATE TRIGGER trg_school_memberships_updated_at
BEFORE UPDATE ON public.school_memberships
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================================
-- Row Level Security
-- Detailed tenant membership policies will be added during
-- the security phase.
-- ============================================================

ALTER TABLE public.school_memberships ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- End of Migration 004
-- ============================================================
