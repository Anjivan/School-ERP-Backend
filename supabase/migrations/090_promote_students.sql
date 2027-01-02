-- Migration 090: promote students to the next class in one step

CREATE OR REPLACE FUNCTION public.promote_students(
    p_tenant_id UUID, p_student_ids UUID[], p_academic_year_id UUID,
    p_class_id UUID, p_section_id UUID, p_user_id UUID
) RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_student UUID;
    v_count INTEGER := 0;
BEGIN
    FOREACH v_student IN ARRAY p_student_ids LOOP
        UPDATE public.student_enrollments
        SET enrollment_status = 'promoted', updated_by = p_user_id
        WHERE tenant_id = p_tenant_id AND student_id = v_student
          AND enrollment_status = 'active' AND is_deleted = FALSE
          AND academic_year_id <> p_academic_year_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'A selected student has no active class to be promoted from';
        END IF;

        INSERT INTO public.student_enrollments
            (tenant_id, student_id, academic_year_id, class_id, section_id, created_by)
        VALUES
            (p_tenant_id, v_student, p_academic_year_id, p_class_id, p_section_id, p_user_id);
        v_count := v_count + 1;
    END LOOP;
    RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.promote_students(UUID, UUID[], UUID, UUID, UUID, UUID)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.promote_students(UUID, UUID[], UUID, UUID, UUID, UUID)
    TO service_role;