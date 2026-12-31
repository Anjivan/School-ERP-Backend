
-- ============================================
-- Migration 005: Create Roles Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.roles (

    -- Primary identification
    role_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    -- NULL means a global predefined ERP role
    tenant_id UUID,

    CONSTRAINT fk_roles_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Role information
    role_name VARCHAR(100) NOT NULL,
    role_code VARCHAR(100) NOT NULL,
    description TEXT,

    -- Role classification
    is_system_role BOOLEAN NOT NULL DEFAULT FALSE,

    -- Global predefined roles must not belong to a tenant.
    -- Custom roles must belong to a tenant.
    CONSTRAINT chk_roles_scope
        CHECK (
            (is_system_role = TRUE AND tenant_id IS NULL)
            OR
            (is_system_role = FALSE AND tenant_id IS NOT NULL)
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
    CONSTRAINT chk_roles_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- Global predefined role codes must be unique.
-- This includes soft-deleted roles.
CREATE UNIQUE INDEX uq_roles_global_role_code
ON public.roles (role_code)
WHERE tenant_id IS NULL;

-- Custom role codes must be unique within each tenant.
-- This includes soft-deleted roles.
CREATE UNIQUE INDEX uq_roles_tenant_role_code
ON public.roles (tenant_id, role_code)
WHERE tenant_id IS NOT NULL;

-- Index for tenant-specific role lookup
CREATE INDEX idx_roles_tenant_id
ON public.roles (tenant_id)
WHERE tenant_id IS NOT NULL;

-- Index for system role lookup
CREATE INDEX idx_roles_is_system_role
ON public.roles (is_system_role);

-- Index for deleted roles / Recycle Bin
CREATE INDEX idx_roles_deleted
ON public.roles (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 005
-- ============================================
