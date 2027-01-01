
-- ============================================================
-- Migration 005: Create Roles Table
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================

CREATE TABLE public.roles (

    role_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- NULL = global platform role
    -- Non-NULL = school-specific role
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

    CONSTRAINT chk_roles_scope
        CHECK (
            (is_system_role = TRUE AND tenant_id IS NULL)
            OR
            (is_system_role = FALSE AND tenant_id IS NOT NULL)
        ),

    CONSTRAINT chk_roles_name
        CHECK (BTRIM(role_name) <> ''),

    CONSTRAINT chk_roles_code
        CHECK (
            role_code = UPPER(BTRIM(role_code))
            AND BTRIM(role_code) <> ''
        ),

    -- Audit tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    CONSTRAINT chk_roles_deletion_status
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

    CONSTRAINT fk_roles_created_by
        FOREIGN KEY (created_by)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_roles_updated_by
        FOREIGN KEY (updated_by)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_roles_deleted_by
        FOREIGN KEY (deleted_by)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT
);

-- ============================================================
-- Unique role codes
-- Keep codes unique even after soft deletion.
-- Restore existing roles instead of creating duplicates.
-- ============================================================

CREATE UNIQUE INDEX uq_roles_global_role_code
    ON public.roles (role_code)
    WHERE tenant_id IS NULL;

CREATE UNIQUE INDEX uq_roles_tenant_role_code
    ON public.roles (tenant_id, role_code)
    WHERE tenant_id IS NOT NULL;

-- ============================================================
-- Indexes
-- ============================================================

CREATE INDEX idx_roles_tenant_id
    ON public.roles (tenant_id)
    WHERE tenant_id IS NOT NULL;

CREATE INDEX idx_roles_system
    ON public.roles (is_system_role);

CREATE INDEX idx_roles_active
    ON public.roles (tenant_id, role_name)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_roles_deleted
    ON public.roles (deleted_at DESC)
    WHERE is_deleted = TRUE;

-- ============================================================
-- Automatic updated_at handling
-- ============================================================

CREATE TRIGGER trg_roles_updated_at
BEFORE UPDATE ON public.roles
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================================
-- Row Level Security
-- Platform and tenant role policies will be added during
-- the security phase.
-- ============================================================

ALTER TABLE public.roles ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- End of Migration 005
-- ============================================================
