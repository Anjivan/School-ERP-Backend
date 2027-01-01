
-- ============================================================
-- Migration 074: Platform Roles and Permissions
-- Vision Reality Multi-Tenant School ERP
-- ============================================================

-- ============================================================
-- 1. PLATFORM ROLES
-- ============================================================

CREATE TABLE public.platform_roles (

    role_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    role_code VARCHAR(100) NOT NULL,
    role_name VARCHAR(150) NOT NULL,
    description TEXT,

    is_system_role BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    CONSTRAINT uq_platform_roles_code
        UNIQUE (role_code),

    CONSTRAINT chk_platform_roles_code
        CHECK (
            role_code = UPPER(BTRIM(role_code))
            AND BTRIM(role_code) <> ''
        ),

    CONSTRAINT chk_platform_roles_name
        CHECK (BTRIM(role_name) <> ''),

    CONSTRAINT chk_platform_roles_deletion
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

    CONSTRAINT fk_platform_roles_created_by
        FOREIGN KEY (created_by)
        REFERENCES public.platform_admin_accounts(platform_admin_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_platform_roles_updated_by
        FOREIGN KEY (updated_by)
        REFERENCES public.platform_admin_accounts(platform_admin_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_platform_roles_deleted_by
        FOREIGN KEY (deleted_by)
        REFERENCES public.platform_admin_accounts(platform_admin_id)
        ON DELETE RESTRICT
);

CREATE INDEX idx_platform_roles_active
    ON public.platform_roles(role_code)
    WHERE is_active = TRUE AND is_deleted = FALSE;


-- ============================================================
-- 2. PLATFORM PERMISSION CATALOGUE
-- ============================================================

CREATE TABLE public.platform_permissions (

    permission_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    permission_code VARCHAR(150) NOT NULL,
    permission_name VARCHAR(150) NOT NULL,

    permission_category VARCHAR(100) NOT NULL,
    description TEXT,

    is_system_permission BOOLEAN NOT NULL DEFAULT TRUE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT uq_platform_permissions_code
        UNIQUE (permission_code),

    CONSTRAINT chk_platform_permission_code
        CHECK (
            permission_code = UPPER(BTRIM(permission_code))
            AND BTRIM(permission_code) <> ''
        ),

    CONSTRAINT chk_platform_permission_name
        CHECK (BTRIM(permission_name) <> ''),

    CONSTRAINT chk_platform_permission_category
        CHECK (BTRIM(permission_category) <> '')
);

CREATE INDEX idx_platform_permissions_category
    ON public.platform_permissions(permission_category);

CREATE INDEX idx_platform_permissions_active
    ON public.platform_permissions(permission_code)
    WHERE is_active = TRUE;


-- ============================================================
-- 3. SEED SIX BUILT-IN PLATFORM ROLES
-- ============================================================

INSERT INTO public.platform_roles (
    role_code,
    role_name,
    description,
    is_system_role
)
VALUES
(
    'PLATFORM_SUPER_ADMIN',
    'Platform Super Admin',
    'Full platform administration and authorization management.',
    TRUE
),
(
    'PLATFORM_OPERATIONS_ADMIN',
    'Platform Operations Admin',
    'Manages school onboarding and platform operations.',
    TRUE
),
(
    'PLATFORM_SUPPORT_ADMIN',
    'Platform Support Admin',
    'Handles customer support and authorized troubleshooting.',
    TRUE
),
(
    'PLATFORM_BILLING_ADMIN',
    'Platform Billing Admin',
    'Manages platform billing and subscription operations.',
    TRUE
),
(
    'PLATFORM_AUDITOR',
    'Platform Auditor',
    'Reviews platform activities and audit records.',
    TRUE
),
(
    'PLATFORM_READ_ONLY',
    'Platform Read Only',
    'Read-only access to specifically authorized platform information.',
    TRUE
);


-- ============================================================
-- 4. SEED CONTROLLED PLATFORM PERMISSION CATALOGUE
-- ============================================================

INSERT INTO public.platform_permissions (
    permission_code,
    permission_name,
    permission_category,
    description
)
VALUES

-- Platform administrator management
(
    'PLATFORM_ADMINS.VIEW',
    'View Platform Administrators',
    'PLATFORM_ADMINISTRATION',
    'View platform administrator accounts.'
),
(
    'PLATFORM_ADMINS.CREATE',
    'Create Platform Administrators',
    'PLATFORM_ADMINISTRATION',
    'Create platform administrator accounts.'
),
(
    'PLATFORM_ADMINS.UPDATE',
    'Update Platform Administrators',
    'PLATFORM_ADMINISTRATION',
    'Update platform administrator information.'
),
(
    'PLATFORM_ADMINS.DEACTIVATE',
    'Deactivate Platform Administrators',
    'PLATFORM_ADMINISTRATION',
    'Deactivate authorized platform administrator accounts.'
),
(
    'PLATFORM_ROLES.MANAGE',
    'Manage Platform Roles',
    'PLATFORM_AUTHORIZATION',
    'Create and manage custom platform roles.'
),
(
    'PLATFORM_PERMISSIONS.VIEW',
    'View Platform Permissions',
    'PLATFORM_AUTHORIZATION',
    'View the controlled platform permission catalogue.'
),
(
    'PLATFORM_ROLE_ASSIGNMENTS.MANAGE',
    'Manage Platform Role Assignments',
    'PLATFORM_AUTHORIZATION',
    'Assign and revoke platform roles.'
),

-- School management
(
    'SCHOOLS.VIEW',
    'View Schools',
    'SCHOOL_MANAGEMENT',
    'View registered schools.'
),
(
    'SCHOOLS.CREATE',
    'Create Schools',
    'SCHOOL_MANAGEMENT',
    'Register new school tenants.'
),
(
    'SCHOOLS.UPDATE',
    'Update Schools',
    'SCHOOL_MANAGEMENT',
    'Update school platform information.'
),
(
    'SCHOOLS.SUSPEND',
    'Suspend Schools',
    'SCHOOL_MANAGEMENT',
    'Suspend school platform access.'
),
(
    'SCHOOLS.RESTORE',
    'Restore Schools',
    'SCHOOL_MANAGEMENT',
    'Restore eligible soft-deleted schools.'
),

-- Support
(
    'SUPPORT.VIEW',
    'View Support Information',
    'SUPPORT',
    'View authorized support information.'
),
(
    'SUPPORT.MANAGE',
    'Manage Support Requests',
    'SUPPORT',
    'Manage platform support requests.'
),
(
    'SUPPORT.ACCESS_SCHOOL_CONTEXT',
    'Access School Support Context',
    'SUPPORT',
    'Access approved school context for support purposes.'
),

-- Billing
(
    'BILLING.VIEW',
    'View Billing',
    'BILLING',
    'View platform billing information.'
),
(
    'BILLING.MANAGE',
    'Manage Billing',
    'BILLING',
    'Manage platform billing operations.'
),

-- Audit
(
    'AUDIT_LOGS.VIEW',
    'View Audit Logs',
    'AUDITING',
    'View authorized platform audit records.'
),
(
    'AUDIT_LOGS.EXPORT',
    'Export Audit Logs',
    'AUDITING',
    'Export authorized audit records.'
),

-- Platform configuration
(
    'PLATFORM_SETTINGS.VIEW',
    'View Platform Settings',
    'PLATFORM_SETTINGS',
    'View platform configuration.'
),
(
    'PLATFORM_SETTINGS.UPDATE',
    'Update Platform Settings',
    'PLATFORM_SETTINGS',
    'Update platform configuration.'
);


-- ============================================================
-- 5. UPDATED_AT TRIGGERS
-- ============================================================

CREATE TRIGGER trg_platform_roles_updated_at
BEFORE UPDATE ON public.platform_roles
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

CREATE TRIGGER trg_platform_permissions_updated_at
BEFORE UPDATE ON public.platform_permissions
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();


-- ============================================================
-- 6. ENABLE ROW LEVEL SECURITY
-- Policies will be created in later security migrations.
-- ============================================================

ALTER TABLE public.platform_roles
ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.platform_permissions
ENABLE ROW LEVEL SECURITY;


-- ============================================================
-- END OF MIGRATION 074
-- ============================================================
