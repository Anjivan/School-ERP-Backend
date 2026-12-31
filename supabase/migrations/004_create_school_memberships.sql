
-- ============================================
-- Migration 004: Create School Memberships Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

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

    -- Prevent duplicate memberships,
    -- including soft-deleted memberships
    CONSTRAINT uq_school_memberships_user_tenant
        UNIQUE (user_id, tenant_id),

    -- Membership status
    membership_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            membership_status IN ('active', 'inactive', 'suspended')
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
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- Index for user membership lookup
CREATE INDEX idx_school_memberships_user_id
ON public.school_memberships (user_id);

-- Index for tenant membership lookup
CREATE INDEX idx_school_memberships_tenant_id
ON public.school_memberships (tenant_id);

-- Index for membership status filtering
CREATE INDEX idx_school_memberships_status
ON public.school_memberships (membership_status);

-- Index for deleted memberships / Recycle Bin
CREATE INDEX idx_school_memberships_deleted
ON public.school_memberships (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 004
-- ============================================
