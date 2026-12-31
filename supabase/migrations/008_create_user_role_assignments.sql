
-- ============================================
-- Migration 008: Create User Role Assignments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.user_role_assignments (

    -- Primary identification
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant identification
    tenant_id UUID NOT NULL,

    -- Membership relationship
    membership_id UUID NOT NULL,

    CONSTRAINT fk_user_role_assignments_membership
        FOREIGN KEY (membership_id)
        REFERENCES public.school_memberships(membership_id)
        ON DELETE RESTRICT,

    -- Role relationship
    role_id UUID NOT NULL,

    CONSTRAINT fk_user_role_assignments_role
        FOREIGN KEY (role_id)
        REFERENCES public.roles(role_id)
        ON DELETE RESTRICT,

    -- Prevent duplicate assignments,
    -- including soft-deleted assignments
    CONSTRAINT uq_user_role_assignments_membership_role
        UNIQUE (membership_id, role_id),

    -- Assignment status
    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            assignment_status IN ('active', 'inactive')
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
    CONSTRAINT chk_user_role_assignments_deletion_status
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
    role_code_value VARCHAR(100);
    role_deleted BOOLEAN;
BEGIN

    -- Get membership information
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

    -- Prevent assignments to inactive or deleted memberships
    IF membership_deleted = TRUE
        OR membership_status_value <> 'active' THEN
        RAISE EXCEPTION 'Cannot assign a role to an inactive or deleted membership';
    END IF;

    -- Automatically derive tenant from membership
    NEW.tenant_id := membership_tenant_id;

    -- Get role information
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

    -- Prevent assignment of deleted roles
    IF role_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot assign a deleted role';
    END IF;

    -- Prevent cross-school custom role assignments
    IF role_tenant_id IS NOT NULL
        AND role_tenant_id <> membership_tenant_id THEN
        RAISE EXCEPTION 'Cannot assign a role belonging to another school';
    END IF;

    -- Platform Super Admin is never a school-level role
    IF UPPER(role_code_value) = 'PLATFORM_SUPER_ADMIN' THEN
        RAISE EXCEPTION 'Platform Super Admin cannot be assigned through school memberships';
    END IF;

    RETURN NEW;

END;
$$;

-- Automatically validate assignments before insertion or updates
CREATE TRIGGER trg_validate_user_role_assignment
BEFORE INSERT OR UPDATE OF membership_id, role_id, tenant_id
ON public.user_role_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_user_role_assignment();

-- ============================================
-- Indexes
-- ============================================

-- Tenant-based assignment lookup
CREATE INDEX idx_user_role_assignments_tenant_id
ON public.user_role_assignments (tenant_id);

-- Membership-based role lookup
CREATE INDEX idx_user_role_assignments_membership_id
ON public.user_role_assignments (membership_id);

-- Role-based user lookup
CREATE INDEX idx_user_role_assignments_role_id
ON public.user_role_assignments (role_id);

-- Assignment status lookup
CREATE INDEX idx_user_role_assignments_status
ON public.user_role_assignments (assignment_status);

-- Recycle Bin lookup
CREATE INDEX idx_user_role_assignments_deleted
ON public.user_role_assignments (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 008
-- ============================================
