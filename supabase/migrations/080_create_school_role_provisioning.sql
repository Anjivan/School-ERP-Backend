
-- ============================================================
-- Migration 079: Automatic School Role Provisioning
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================

-- Create the four standard roles for one school.
CREATE OR REPLACE FUNCTION public.provision_school_default_roles(
    p_tenant_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF p_tenant_id IS NULL THEN
        RAISE EXCEPTION 'Tenant ID cannot be NULL';
    END IF;

    INSERT INTO public.roles (
        tenant_id,
        role_name,
        role_code,
        description,
        is_system_role
    )
    VALUES
    (
        p_tenant_id,
        'School Administrator',
        'SCHOOL_ADMIN',
        'Full administrative access within the school, subject to platform and security boundaries.',
        FALSE
    ),
    (
        p_tenant_id,
        'Teacher',
        'TEACHER',
        'Access to assigned classes, subjects, attendance, marks and homework.',
        FALSE
    ),
    (
        p_tenant_id,
        'Parent',
        'PARENT',
        'Access to information belonging to linked children.',
        FALSE
    ),
    (
        p_tenant_id,
        'Student',
        'STUDENT',
        'Access to the individual student’s own academic and personal information.',
        FALSE
    )
    ON CONFLICT (tenant_id, role_code)
        WHERE tenant_id IS NOT NULL
    DO NOTHING;
END;
$$;


-- Automatically provision roles whenever a school is created.
CREATE OR REPLACE FUNCTION public.trigger_provision_school_default_roles()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
    PERFORM public.provision_school_default_roles(NEW.tenant_id);
    RETURN NEW;
END;
$$;


CREATE TRIGGER trg_provision_school_default_roles
AFTER INSERT ON public.schools
FOR EACH ROW
EXECUTE FUNCTION public.trigger_provision_school_default_roles();


-- Provision roles for schools that already exist.
DO $$
DECLARE
    school_record RECORD;
BEGIN
    FOR school_record IN
        SELECT tenant_id
        FROM public.schools
        WHERE is_deleted = FALSE
    LOOP
        PERFORM public.provision_school_default_roles(
            school_record.tenant_id
        );
    END LOOP;
END;
$$;


-- Restrict direct execution of provisioning functions.
REVOKE ALL ON FUNCTION
    public.provision_school_default_roles(UUID)
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    public.trigger_provision_school_default_roles()
FROM PUBLIC, anon, authenticated;


-- ============================================================
-- END OF MIGRATION 079
-- ============================================================
