
-- ============================================================
-- Migration 075: Platform Role-Permission Mappings
-- Vision Reality Multi-Tenant School ERP
-- ============================================================

-- ============================================================
-- 1. CREATE ROLE-PERMISSION MAPPING TABLE
-- ============================================================

CREATE TABLE public.platform_role_permissions (

    role_permission_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    role_id UUID NOT NULL,
    permission_id UUID NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_platform_role_permissions_role
        FOREIGN KEY (role_id)
        REFERENCES public.platform_roles(role_id)
        ON DELETE RESTRICT,

    CONSTRAINT fk_platform_role_permissions_permission
        FOREIGN KEY (permission_id)
        REFERENCES public.platform_permissions(permission_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_platform_role_permission
        UNIQUE (role_id, permission_id)
);

CREATE INDEX idx_platform_role_permissions_role
    ON public.platform_role_permissions(role_id);

CREATE INDEX idx_platform_role_permissions_permission
    ON public.platform_role_permissions(permission_id);


-- ============================================================
-- 2. SUPER ADMIN
-- Receives every active permission in the catalogue.
-- ============================================================

INSERT INTO public.platform_role_permissions (
    role_id,
    permission_id
)
SELECT
    r.role_id,
    p.permission_id
FROM public.platform_roles r
CROSS JOIN public.platform_permissions p
WHERE r.role_code = 'PLATFORM_SUPER_ADMIN'
  AND r.is_system_role = TRUE
  AND r.is_deleted = FALSE
  AND p.is_active = TRUE;


-- ============================================================
-- 3. OPERATIONS ADMIN
-- ============================================================

INSERT INTO public.platform_role_permissions (
    role_id,
    permission_id
)
SELECT
    r.role_id,
    p.permission_id
FROM public.platform_roles r
JOIN public.platform_permissions p
    ON p.permission_code IN (
        'SCHOOLS.VIEW',
        'SCHOOLS.CREATE',
        'SCHOOLS.UPDATE',
        'SCHOOLS.SUSPEND',
        'SCHOOLS.RESTORE',
        'PLATFORM_SETTINGS.VIEW'
    )
WHERE r.role_code = 'PLATFORM_OPERATIONS_ADMIN'
  AND r.is_deleted = FALSE
  AND p.is_active = TRUE;


-- ============================================================
-- 4. SUPPORT ADMIN
-- ============================================================

INSERT INTO public.platform_role_permissions (
    role_id,
    permission_id
)
SELECT
    r.role_id,
    p.permission_id
FROM public.platform_roles r
JOIN public.platform_permissions p
    ON p.permission_code IN (
        'SCHOOLS.VIEW',
        'SUPPORT.VIEW',
        'SUPPORT.MANAGE',
        'SUPPORT.ACCESS_SCHOOL_CONTEXT'
    )
WHERE r.role_code = 'PLATFORM_SUPPORT_ADMIN'
  AND r.is_deleted = FALSE
  AND p.is_active = TRUE;


-- ============================================================
-- 5. BILLING ADMIN
-- ============================================================

INSERT INTO public.platform_role_permissions (
    role_id,
    permission_id
)
SELECT
    r.role_id,
    p.permission_id
FROM public.platform_roles r
JOIN public.platform_permissions p
    ON p.permission_code IN (
        'SCHOOLS.VIEW',
        'BILLING.VIEW',
        'BILLING.MANAGE'
    )
WHERE r.role_code = 'PLATFORM_BILLING_ADMIN'
  AND r.is_deleted = FALSE
  AND p.is_active = TRUE;


-- ============================================================
-- 6. AUDITOR
-- ============================================================

INSERT INTO public.platform_role_permissions (
    role_id,
    permission_id
)
SELECT
    r.role_id,
    p.permission_id
FROM public.platform_roles r
JOIN public.platform_permissions p
    ON p.permission_code IN (
        'SCHOOLS.VIEW',
        'AUDIT_LOGS.VIEW',
        'AUDIT_LOGS.EXPORT',
        'PLATFORM_SETTINGS.VIEW'
    )
WHERE r.role_code = 'PLATFORM_AUDITOR'
  AND r.is_deleted = FALSE
  AND p.is_active = TRUE;


-- ============================================================
-- 7. READ-ONLY ADMIN
-- ============================================================

INSERT INTO public.platform_role_permissions (
    role_id,
    permission_id
)
SELECT
    r.role_id,
    p.permission_id
FROM public.platform_roles r
JOIN public.platform_permissions p
    ON p.permission_code IN (
        'SCHOOLS.VIEW',
        'SUPPORT.VIEW',
        'BILLING.VIEW',
        'AUDIT_LOGS.VIEW',
        'PLATFORM_SETTINGS.VIEW',
        'PLATFORM_PERMISSIONS.VIEW'
    )
WHERE r.role_code = 'PLATFORM_READ_ONLY'
  AND r.is_deleted = FALSE
  AND p.is_active = TRUE;


-- ============================================================
-- 8. ENABLE ROW LEVEL SECURITY
-- Policies will be added in later migrations.
-- ============================================================

ALTER TABLE public.platform_role_permissions
ENABLE ROW LEVEL SECURITY;


-- ============================================================
-- END OF MIGRATION 075
-- ============================================================
