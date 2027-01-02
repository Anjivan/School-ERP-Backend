-- Migration 088: allow student accounts too

CREATE OR REPLACE FUNCTION public.provision_school_user(
    p_tenant_id UUID, p_user_id UUID, p_type TEXT, p_record_id UUID, p_created_by UUID
) RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_name TEXT;
    v_phone TEXT;
    v_membership UUID;
    v_role UUID;
BEGIN
    IF p_type = 'teacher' THEN
        SELECT concat_ws(' ', first_name, last_name), phone INTO v_name, v_phone
        FROM public.staff
        WHERE staff_id = p_record_id AND tenant_id = p_tenant_id
          AND user_id IS NULL AND is_deleted = FALSE
        FOR UPDATE;
    ELSIF p_type = 'parent' THEN
        SELECT concat_ws(' ', first_name, last_name), phone INTO v_name, v_phone
        FROM public.guardians
        WHERE guardian_id = p_record_id AND tenant_id = p_tenant_id
          AND user_id IS NULL AND is_deleted = FALSE
        FOR UPDATE;
    ELSIF p_type = 'student' THEN
        SELECT concat_ws(' ', first_name, last_name) INTO v_name
        FROM public.students
        WHERE student_id = p_record_id AND tenant_id = p_tenant_id
          AND user_id IS NULL AND is_deleted = FALSE
        FOR UPDATE;
    END IF;

    IF v_name IS NULL THEN
        RAISE EXCEPTION 'Record not found or it already has a login';
    END IF;

    INSERT INTO public.user_accounts (user_id, full_name, phone)
    VALUES (p_user_id, v_name, v_phone);

    INSERT INTO public.school_memberships (user_id, tenant_id, created_by)
    VALUES (p_user_id, p_tenant_id, p_created_by)
    RETURNING membership_id INTO v_membership;

    SELECT role_id INTO v_role FROM public.roles
    WHERE tenant_id = p_tenant_id AND role_code = upper(p_type) AND is_deleted = FALSE;
    IF v_role IS NULL THEN
        RAISE EXCEPTION 'Role is not set up for this school';
    END IF;

    INSERT INTO public.user_role_assignments (tenant_id, membership_id, role_id, created_by)
    VALUES (p_tenant_id, v_membership, v_role, p_created_by);

    IF p_type = 'teacher' THEN
        UPDATE public.staff SET user_id = p_user_id, updated_by = p_created_by
        WHERE staff_id = p_record_id;
    ELSIF p_type = 'student' THEN
        UPDATE public.students SET user_id = p_user_id, updated_by = p_created_by
        WHERE student_id = p_record_id;
    ELSE
        UPDATE public.guardians SET user_id = p_user_id, updated_by = p_created_by
        WHERE guardian_id = p_record_id;
    END IF;
END;
$$;