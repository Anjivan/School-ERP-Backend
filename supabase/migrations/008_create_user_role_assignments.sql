
-- ============================================
-- Migration 008: Create User Role Assignments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.user_role_assignments (
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    membership_id UUID NOT NULL
        REFERENCES public.school_memberships(membership_id)
        ON DELETE RESTRICT,

    role_id UUID NOT NULL
        REFERENCES public.roles(role_id)
        ON DELETE RESTRICT,

    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active',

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

    CONSTRAINT uq_user_role_assignments_membership_role
        UNIQUE (membership_id, role_id),

    CONSTRAINT chk_user_role_assignments_status
        CHECK (assignment_status IN ('active', 'inactive')),

    CONSTRAINT chk_user_role_assignments_deletion_status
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
        )
);

-- ============================================
-- Tenant and Role Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_user_role_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    membership_tenant_id UUID;
    membership_status_value VARCHAR(20);
    membership_deleted BOOLEAN;

    role_tenant_id UUID;
    role_code_value VARCHAR(150);
    role_deleted BOOLEAN;
BEGIN
    -- Validate school membership
    SELECT
        tenant_id,
        membership_status,
        is_deleted
    INTO
        membership_tenant_id,
        membership_status_value,
        membership_deleted
    FROM public.school_memberships
    WHERE membership_id = NEW.membership_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'School membership does not exist';
    END IF;

    IF membership_deleted
        OR membership_status_value <> 'active' THEN
        RAISE EXCEPTION
            'Cannot assign a role to an inactive or deleted membership';
    END IF;

    -- Derive tenant from the membership.
    -- Do not trust a tenant_id supplied by the application.
    NEW.tenant_id := membership_tenant_id;

    -- Validate role
    SELECT
        tenant_id,
        role_code,
        is_deleted
    INTO
        role_tenant_id,
        role_code_value,
        role_deleted
    FROM public.roles
    WHERE role_id = NEW.role_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Role does not exist';
    END IF;

    IF role_deleted THEN
        RAISE EXCEPTION 'Cannot assign a deleted role';
    END IF;

    -- Global roles can be assigned to school memberships,
    -- except the platform Super Admin role.
    IF role_tenant_id IS NOT NULL
        AND role_tenant_id <> membership_tenant_id THEN
        RAISE EXCEPTION
            'Cannot assign a role belonging to another school';
    END IF;

    IF UPPER(role_code_value) = 'PLATFORM_SUPER_ADMIN' THEN
        RAISE EXCEPTION
            'Platform Super Admin cannot be assigned through school memberships';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_user_role_assignment
BEFORE INSERT OR UPDATE OF membership_id, role_id, tenant_id
ON public.user_role_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_user_role_assignment();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_user_role_assignments_tenant_id
    ON public.user_role_assignments (tenant_id);

CREATE INDEX idx_user_role_assignments_membership_id
    ON public.user_role_assignments (membership_id);

CREATE INDEX idx_user_role_assignments_role_id
    ON public.user_role_assignments (role_id);

CREATE INDEX idx_user_role_assignments_status
    ON public.user_role_assignments (assignment_status);

CREATE INDEX idx_user_role_assignments_active
    ON public.user_role_assignments (tenant_id, membership_id)
    WHERE is_deleted = FALSE
      AND assignment_status = 'active';

CREATE INDEX idx_user_role_assignments_deleted
    ON public.user_role_assignments (deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_user_role_assignments_updated_at
BEFORE UPDATE ON public.user_role_assignments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.user_role_assignments ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 008
-- ============================================
