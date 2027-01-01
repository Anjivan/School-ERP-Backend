
-- ============================================================
-- Migration 077: Platform Authorization Helpers and Protections
-- Vision Reality Multi-Tenant School ERP
-- ============================================================

-- ============================================================
-- 1. INTERNAL SERIALIZATION GUARD
-- ============================================================

CREATE TABLE public.platform_security_guard (
    guard_key VARCHAR(100) PRIMARY KEY,
    description TEXT NOT NULL,
    lock_version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_platform_security_guard_version
        CHECK (lock_version >= 0)
);

INSERT INTO public.platform_security_guard (
    guard_key,
    description
)
VALUES (
    'LAST_SUPER_ADMIN',
    'Serializes changes that may remove the last active Platform Super Admin.'
);

ALTER TABLE public.platform_security_guard
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.platform_security_guard
FROM PUBLIC, anon, authenticated;


-- ============================================================
-- 2. ACTIVE PLATFORM ADMIN CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_active_platform_admin()
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.platform_admin_accounts pa
        WHERE pa.platform_admin_id = auth.uid()
          AND pa.account_status = 'active'
          AND pa.is_deleted = FALSE
    );
$$;


-- ============================================================
-- 3. PLATFORM PERMISSION CHECK
-- Multiple active roles produce a union of permissions.
-- Super Admin automatically receives all active permissions.
-- ============================================================

CREATE OR REPLACE FUNCTION public.platform_admin_has_permission(
    p_permission_code TEXT
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.platform_admin_accounts pa
        JOIN public.platform_admin_role_assignments ara
            ON ara.platform_admin_id = pa.platform_admin_id
        JOIN public.platform_roles pr
            ON pr.role_id = ara.role_id
        WHERE pa.platform_admin_id = auth.uid()
          AND pa.account_status = 'active'
          AND pa.is_deleted = FALSE
          AND ara.assignment_status = 'active'
          AND pr.is_active = TRUE
          AND pr.is_deleted = FALSE
          AND EXISTS (
              SELECT 1
              FROM public.platform_permissions pp
              WHERE pp.permission_code =
                    UPPER(BTRIM(p_permission_code))
                AND pp.is_active = TRUE
                AND (
                    pr.role_code = 'PLATFORM_SUPER_ADMIN'
                    OR EXISTS (
                        SELECT 1
                        FROM public.platform_role_permissions prp
                        WHERE prp.role_id = pr.role_id
                          AND prp.permission_id = pp.permission_id
                    )
                )
          )
    );
$$;


-- ============================================================
-- 4. INTERNAL SUPER ADMIN CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_active_platform_super_admin(
    p_platform_admin_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.platform_admin_accounts pa
        JOIN public.platform_admin_role_assignments ara
            ON ara.platform_admin_id = pa.platform_admin_id
        JOIN public.platform_roles pr
            ON pr.role_id = ara.role_id
        WHERE pa.platform_admin_id = p_platform_admin_id
          AND pa.account_status = 'active'
          AND pa.is_deleted = FALSE
          AND ara.assignment_status = 'active'
          AND pr.role_code = 'PLATFORM_SUPER_ADMIN'
          AND pr.is_active = TRUE
          AND pr.is_deleted = FALSE
    );
$$;


-- ============================================================
-- 5. INTERNAL SUPER ADMIN COUNT
-- ============================================================

CREATE OR REPLACE FUNCTION public.count_active_platform_super_admins()
RETURNS INTEGER
LANGUAGE SQL
VOLATILE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT COUNT(DISTINCT pa.platform_admin_id)::INTEGER
    FROM public.platform_admin_accounts pa
    JOIN public.platform_admin_role_assignments ara
        ON ara.platform_admin_id = pa.platform_admin_id
    JOIN public.platform_roles pr
        ON pr.role_id = ara.role_id
    WHERE pa.account_status = 'active'
      AND pa.is_deleted = FALSE
      AND ara.assignment_status = 'active'
      AND pr.role_code = 'PLATFORM_SUPER_ADMIN'
      AND pr.is_active = TRUE
      AND pr.is_deleted = FALSE;
$$;


-- ============================================================
-- 6. SERIALIZE SUPER ADMIN CHANGES
-- ============================================================

CREATE OR REPLACE FUNCTION public.lock_platform_super_admin_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    guard_found BOOLEAN;
BEGIN
    UPDATE public.platform_security_guard
    SET lock_version = lock_version + 1
    WHERE guard_key = 'LAST_SUPER_ADMIN'
    RETURNING TRUE INTO guard_found;

    IF guard_found IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION
            'Platform security guard is missing. Operation rejected.';
    END IF;

    RETURN NEW;
END;
$$;


-- ============================================================
-- 7. VERIFY AT LEAST ONE ACTIVE SUPER ADMIN REMAINS
-- ============================================================

CREATE OR REPLACE FUNCTION public.verify_platform_super_admin_remains()
RETURNS TRIGGER
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    remaining_count INTEGER;
BEGIN
    SELECT COUNT(DISTINCT pa.platform_admin_id)::INTEGER
    INTO remaining_count
    FROM public.platform_admin_accounts pa
    JOIN public.platform_admin_role_assignments ara
        ON ara.platform_admin_id = pa.platform_admin_id
    JOIN public.platform_roles pr
        ON pr.role_id = ara.role_id
    WHERE pa.account_status = 'active'
      AND pa.is_deleted = FALSE
      AND ara.assignment_status = 'active'
      AND pr.role_code = 'PLATFORM_SUPER_ADMIN'
      AND pr.is_active = TRUE
      AND pr.is_deleted = FALSE;

    IF remaining_count < 1 THEN
        RAISE EXCEPTION
            'Operation rejected: at least one active PLATFORM_SUPER_ADMIN must remain';
    END IF;

    RETURN NEW;
END;
$$;


-- ============================================================
-- 8. ACCOUNT CHANGE PROTECTION
-- ============================================================

DROP TRIGGER IF EXISTS trg_lock_super_admin_account_change
ON public.platform_admin_accounts;

DROP TRIGGER IF EXISTS trg_verify_super_admin_account_change
ON public.platform_admin_accounts;

CREATE TRIGGER trg_lock_super_admin_account_change
BEFORE UPDATE
ON public.platform_admin_accounts
FOR EACH ROW
WHEN (
    OLD.account_status IS DISTINCT FROM NEW.account_status
    OR OLD.is_deleted IS DISTINCT FROM NEW.is_deleted
)
EXECUTE FUNCTION public.lock_platform_super_admin_changes();

CREATE TRIGGER trg_verify_super_admin_account_change
AFTER UPDATE
ON public.platform_admin_accounts
FOR EACH ROW
WHEN (
    OLD.account_status IS DISTINCT FROM NEW.account_status
    OR OLD.is_deleted IS DISTINCT FROM NEW.is_deleted
)
EXECUTE FUNCTION public.verify_platform_super_admin_remains();


-- ============================================================
-- 9. ROLE ASSIGNMENT CHANGE PROTECTION
-- ============================================================

DROP TRIGGER IF EXISTS trg_a_lock_super_admin_assignment_change
ON public.platform_admin_role_assignments;

DROP TRIGGER IF EXISTS trg_verify_super_admin_assignment_change
ON public.platform_admin_role_assignments;

CREATE TRIGGER trg_a_lock_super_admin_assignment_change
BEFORE UPDATE
ON public.platform_admin_role_assignments
FOR EACH ROW
WHEN (
    OLD.assignment_status IS DISTINCT FROM NEW.assignment_status
    OR OLD.role_id IS DISTINCT FROM NEW.role_id
    OR OLD.platform_admin_id IS DISTINCT FROM NEW.platform_admin_id
)
EXECUTE FUNCTION public.lock_platform_super_admin_changes();

CREATE TRIGGER trg_verify_super_admin_assignment_change
AFTER UPDATE
ON public.platform_admin_role_assignments
FOR EACH ROW
WHEN (
    OLD.assignment_status IS DISTINCT FROM NEW.assignment_status
    OR OLD.role_id IS DISTINCT FROM NEW.role_id
    OR OLD.platform_admin_id IS DISTINCT FROM NEW.platform_admin_id
)
EXECUTE FUNCTION public.verify_platform_super_admin_remains();


-- ============================================================
-- 10. ROLE STATUS CHANGE PROTECTION
-- ============================================================

DROP TRIGGER IF EXISTS trg_lock_super_admin_role_change
ON public.platform_roles;

DROP TRIGGER IF EXISTS trg_verify_super_admin_role_change
ON public.platform_roles;

CREATE TRIGGER trg_lock_super_admin_role_change
BEFORE UPDATE
ON public.platform_roles
FOR EACH ROW
WHEN (
    OLD.is_active IS DISTINCT FROM NEW.is_active
    OR OLD.is_deleted IS DISTINCT FROM NEW.is_deleted
    OR OLD.role_code IS DISTINCT FROM NEW.role_code
)
EXECUTE FUNCTION public.lock_platform_super_admin_changes();

CREATE TRIGGER trg_verify_super_admin_role_change
AFTER UPDATE
ON public.platform_roles
FOR EACH ROW
WHEN (
    OLD.is_active IS DISTINCT FROM NEW.is_active
    OR OLD.is_deleted IS DISTINCT FROM NEW.is_deleted
    OR OLD.role_code IS DISTINCT FROM NEW.role_code
)
EXECUTE FUNCTION public.verify_platform_super_admin_remains();


-- ============================================================
-- 11. PROTECT PLATFORM ROLES
-- Built-in roles are immutable.
-- Custom roles cannot be promoted to system roles.
-- Custom roles with active assignments cannot be soft-deleted.
-- No platform role may be physically deleted.
-- ============================================================

CREATE OR REPLACE FUNCTION public.protect_platform_system_roles()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Platform roles cannot be permanently deleted. Use authorized soft deletion for custom roles.';
    END IF;

    -- Protect built-in platform roles.
    IF OLD.is_system_role THEN
        IF NEW.role_code IS DISTINCT FROM OLD.role_code
           OR NEW.role_name IS DISTINCT FROM OLD.role_name
           OR NEW.is_system_role IS DISTINCT FROM OLD.is_system_role
           OR NEW.is_active IS DISTINCT FROM OLD.is_active
           OR NEW.is_deleted IS DISTINCT FROM OLD.is_deleted
        THEN
            RAISE EXCEPTION
                'Built-in platform roles cannot be renamed, deactivated or deleted';
        END IF;
    END IF;

    -- Custom roles cannot become system roles.
    IF OLD.is_system_role = FALSE
       AND NEW.is_system_role = TRUE THEN
        RAISE EXCEPTION
            'Custom platform roles cannot be promoted to built-in system roles';
    END IF;

    -- Prevent soft deletion while active assignments exist.
    IF OLD.is_deleted = FALSE
       AND NEW.is_deleted = TRUE
       AND EXISTS (
           SELECT 1
           FROM public.platform_admin_role_assignments ara
           WHERE ara.role_id = OLD.role_id
             AND ara.assignment_status = 'active'
       )
    THEN
        RAISE EXCEPTION
            'Cannot delete a platform role while active administrator assignments exist. Revoke its assignments first.';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_platform_system_roles
ON public.platform_roles;

CREATE TRIGGER trg_protect_platform_system_roles
BEFORE UPDATE OR DELETE
ON public.platform_roles
FOR EACH ROW
EXECUTE FUNCTION public.protect_platform_system_roles();


-- ============================================================
-- 12. PROTECT BUILT-IN PLATFORM PERMISSIONS
-- ============================================================

CREATE OR REPLACE FUNCTION public.protect_platform_system_permissions()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Platform permissions cannot be permanently deleted';
    END IF;

    -- Prevent changing system/custom classification.
    IF NEW.is_system_permission IS DISTINCT FROM OLD.is_system_permission THEN
        RAISE EXCEPTION
            'System permission classification cannot be changed';
    END IF;

    IF OLD.is_system_permission THEN
        IF NEW.permission_code IS DISTINCT FROM OLD.permission_code
           OR NEW.permission_name IS DISTINCT FROM OLD.permission_name
           OR NEW.permission_category IS DISTINCT FROM OLD.permission_category
           OR NEW.is_active IS DISTINCT FROM OLD.is_active
        THEN
            RAISE EXCEPTION
                'Built-in platform permissions cannot be renamed or deactivated';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_platform_system_permissions
ON public.platform_permissions;

CREATE TRIGGER trg_protect_platform_system_permissions
BEFORE UPDATE OR DELETE
ON public.platform_permissions
FOR EACH ROW
EXECUTE FUNCTION public.protect_platform_system_permissions();


-- ============================================================
-- 13. PREVENT PHYSICAL DELETION OF PLATFORM ADMIN ACCOUNTS
-- ============================================================

CREATE OR REPLACE FUNCTION public.prevent_platform_admin_hard_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    RAISE EXCEPTION
        'Platform administrator accounts cannot be permanently deleted';
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_platform_admin_hard_delete
ON public.platform_admin_accounts;

CREATE TRIGGER trg_prevent_platform_admin_hard_delete
BEFORE DELETE
ON public.platform_admin_accounts
FOR EACH ROW
EXECUTE FUNCTION public.prevent_platform_admin_hard_delete();


-- ============================================================
-- 14. PREVENT PHYSICAL DELETION OF ROLE ASSIGNMENT HISTORY
-- ============================================================

CREATE OR REPLACE FUNCTION public.prevent_platform_assignment_hard_delete()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    RAISE EXCEPTION
        'Platform role assignment history cannot be permanently deleted';
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_platform_assignment_hard_delete
ON public.platform_admin_role_assignments;

CREATE TRIGGER trg_prevent_platform_assignment_hard_delete
BEFORE DELETE
ON public.platform_admin_role_assignments
FOR EACH ROW
EXECUTE FUNCTION public.prevent_platform_assignment_hard_delete();


-- ============================================================
-- 15. VALIDATE PLATFORM ROLE ASSIGNMENTS
-- ============================================================

CREATE OR REPLACE FUNCTION public.validate_platform_admin_role_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    admin_status TEXT;
    admin_deleted BOOLEAN;
    role_active BOOLEAN;
    role_deleted BOOLEAN;
BEGIN
    IF NEW.assignment_status = 'active' THEN

        SELECT account_status, is_deleted
        INTO admin_status, admin_deleted
        FROM public.platform_admin_accounts
        WHERE platform_admin_id = NEW.platform_admin_id
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Platform administrator account does not exist';
        END IF;

        IF admin_status <> 'active' OR admin_deleted THEN
            RAISE EXCEPTION
                'Cannot assign a role to an inactive or deleted platform administrator';
        END IF;

        SELECT is_active, is_deleted
        INTO role_active, role_deleted
        FROM public.platform_roles
        WHERE role_id = NEW.role_id
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Platform role does not exist';
        END IF;

        IF NOT role_active OR role_deleted THEN
            RAISE EXCEPTION
                'Cannot assign an inactive or deleted platform role';
        END IF;

    END IF;

    IF NEW.assignment_status = 'revoked'
       AND (
           NEW.revoked_at IS NULL
           OR NEW.revoked_by IS NULL
       ) THEN
        RAISE EXCEPTION
            'Revoked role assignments require revoked_at and revoked_by';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_platform_admin_role_assignment
ON public.platform_admin_role_assignments;

CREATE TRIGGER trg_validate_platform_admin_role_assignment
BEFORE INSERT OR UPDATE
ON public.platform_admin_role_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_platform_admin_role_assignment();


-- ============================================================
-- 16. FUNCTION EXECUTION PRIVILEGES
-- ============================================================

REVOKE ALL ON FUNCTION public.is_active_platform_admin()
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION public.platform_admin_has_permission(TEXT)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION public.is_active_platform_super_admin(UUID)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.count_active_platform_super_admins()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.lock_platform_super_admin_changes()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.verify_platform_super_admin_remains()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.protect_platform_system_roles()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.protect_platform_system_permissions()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.prevent_platform_admin_hard_delete()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.prevent_platform_assignment_hard_delete()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION public.validate_platform_admin_role_assignment()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.is_active_platform_admin()
TO authenticated;

GRANT EXECUTE ON FUNCTION public.platform_admin_has_permission(TEXT)
TO authenticated;


-- ============================================================
-- END OF MIGRATION 077
-- ============================================================
