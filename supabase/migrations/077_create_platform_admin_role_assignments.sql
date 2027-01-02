
-- ============================================================
-- Migration 076: Platform Administrator Role Assignments
-- Vision Reality Multi-Tenant School ERP
-- ============================================================

CREATE TABLE public.platform_admin_role_assignments (

    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    platform_admin_id UUID NOT NULL,
    role_id UUID NOT NULL,

    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active',

    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    assigned_by UUID NOT NULL,

    revoked_at TIMESTAMPTZ,
    revoked_by UUID,

    CONSTRAINT fk_platform_assignment_admin
        FOREIGN KEY (platform_admin_id)
        REFERENCES public.platform_admin_accounts(platform_admin_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_platform_assignment_role
        FOREIGN KEY (role_id)
        REFERENCES public.platform_roles(role_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_platform_assignment_assigned_by
        FOREIGN KEY (assigned_by)
        REFERENCES public.platform_admin_accounts(platform_admin_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_platform_assignment_revoked_by
        FOREIGN KEY (revoked_by)
        REFERENCES public.platform_admin_accounts(platform_admin_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_platform_assignment_status
        CHECK (
            assignment_status IN ('active', 'revoked')
        ),

    CONSTRAINT chk_platform_assignment_revocation
        CHECK (
            (
                assignment_status = 'active'
                AND revoked_at IS NULL
                AND revoked_by IS NULL
            )
            OR
            (
                assignment_status = 'revoked'
                AND revoked_at IS NOT NULL
                AND revoked_by IS NOT NULL
            )
        )
);

-- One active assignment of a particular role per administrator.
CREATE UNIQUE INDEX uq_active_platform_admin_role
    ON public.platform_admin_role_assignments (
        platform_admin_id,
        role_id
    )
    WHERE assignment_status = 'active';

-- Efficient lookup of active roles for an administrator.
CREATE INDEX idx_platform_admin_assignments_active
    ON public.platform_admin_role_assignments (
        platform_admin_id
    )
    WHERE assignment_status = 'active';

CREATE INDEX idx_platform_admin_assignments_role
    ON public.platform_admin_role_assignments (role_id);

CREATE INDEX idx_platform_admin_assignments_history
    ON public.platform_admin_role_assignments (
        platform_admin_id,
        assigned_at DESC
    );

-- Enable RLS. Policies will be created in later migrations.
ALTER TABLE public.platform_admin_role_assignments
ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- END OF MIGRATION 076
-- ============================================================
