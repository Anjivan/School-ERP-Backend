-- Assign an active fee structure to one enrollment with its items and installments.
-- Runs as the caller, so row level security still applies. All or nothing.
BEGIN;

-- 083 gave these two tables read rules only
DROP POLICY IF EXISTS vr200_fee_assignment_items_insert ON public.student_fee_assignment_items;
CREATE POLICY vr200_fee_assignment_items_insert ON public.student_fee_assignment_items
FOR INSERT TO authenticated
WITH CHECK (
    public.has_school_permission(tenant_id, 'FEES.MANAGE')
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

DROP POLICY IF EXISTS vr200_fee_installments_insert ON public.fee_installments;
CREATE POLICY vr200_fee_installments_insert ON public.fee_installments
FOR INSERT TO authenticated
WITH CHECK (
    public.has_school_permission(tenant_id, 'FEES.MANAGE')
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE OR REPLACE FUNCTION public.assign_student_fee(
    p_tenant_id UUID,
    p_enrollment_id UUID,
    p_fee_structure_id UUID,
    p_optional_item_ids UUID[],
    p_installments JSONB
) RETURNS UUID
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_assignment UUID;
    v_total NUMERIC(14,2);
    v_planned NUMERIC(14,2);
BEGIN
    INSERT INTO public.student_fee_assignments
        (tenant_id, enrollment_id, fee_structure_id, assigned_by)
    VALUES (p_tenant_id, p_enrollment_id, p_fee_structure_id, auth.uid())
    RETURNING student_fee_assignment_id INTO v_assignment;

    INSERT INTO public.student_fee_assignment_items
        (tenant_id, student_fee_assignment_id, fee_structure_item_id,
         fee_category_id, item_name, fee_amount, is_optional, created_by)
    SELECT p_tenant_id, v_assignment, i.fee_structure_item_id,
           i.fee_category_id, c.category_name, i.fee_amount, i.is_optional, auth.uid()
    FROM public.fee_structure_items i
    JOIN public.fee_categories c ON c.fee_category_id = i.fee_category_id
    WHERE i.tenant_id = p_tenant_id
      AND i.fee_structure_id = p_fee_structure_id
      AND i.status = 'active' AND i.is_deleted = FALSE
      AND (NOT i.is_optional
           OR i.fee_structure_item_id = ANY (COALESCE(p_optional_item_ids, '{}')));

    SELECT COALESCE(SUM(fee_amount), 0) INTO v_total
    FROM public.student_fee_assignment_items
    WHERE student_fee_assignment_id = v_assignment;

    IF v_total <= 0 THEN
        RAISE EXCEPTION 'This fee structure has no amount to assign';
    END IF;

    INSERT INTO public.fee_installments
        (tenant_id, student_fee_assignment_id, installment_number,
         installment_name, installment_amount, due_date, created_by)
    SELECT p_tenant_id, v_assignment, e.number, 'Installment ' || e.number,
           (e.item ->> 'amount')::NUMERIC, (e.item ->> 'due_date')::DATE, auth.uid()
    FROM jsonb_array_elements(p_installments) WITH ORDINALITY AS e(item, number);

    SELECT COALESCE(SUM(installment_amount), 0) INTO v_planned
    FROM public.fee_installments
    WHERE student_fee_assignment_id = v_assignment;

    IF v_planned <> v_total THEN
        RAISE EXCEPTION 'Installments total % but the fee total is %', v_planned, v_total;
    END IF;

    RETURN v_assignment;
END;
$$;

REVOKE ALL ON FUNCTION public.assign_student_fee(UUID, UUID, UUID, UUID[], JSONB)
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.assign_student_fee(UUID, UUID, UUID, UUID[], JSONB)
    TO authenticated;

COMMIT;