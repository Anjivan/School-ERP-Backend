-- Migration 086: create a school administrator account

CREATE OR REPLACE FUNCTION public.provision_school_admin(
    p_tenant_id UUID, p_user_id UUID, p_full_name TEXT
) RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_membership UUID;
    v_role UUID;
BEGIN
    SELECT r.role_id INTO v_role
    FROM public.roles r
    JOIN public.schools s ON s.tenant_id = r.tenant_id
    WHERE r.tenant_id = p_tenant_id AND r.role_code = 'SCHOOL_ADMIN'
      AND r.is_deleted = FALSE AND s.is_deleted = FALSE;
    IF v_role IS NULL THEN
        RAISE EXCEPTION 'School not found or its roles are not set up';
    END IF;

    INSERT INTO public.user_accounts (user_id, full_name)
    VALUES (p_user_id, p_full_name);

    INSERT INTO public.school_memberships (user_id, tenant_id)
    VALUES (p_user_id, p_tenant_id)
    RETURNING membership_id INTO v_membership;

    INSERT INTO public.user_role_assignments (tenant_id, membership_id, role_id)
    VALUES (p_tenant_id, v_membership, v_role);
END;
$$;

REVOKE ALL ON FUNCTION public.provision_school_admin(UUID, UUID, TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.provision_school_admin(UUID, UUID, TEXT)
    TO service_role;