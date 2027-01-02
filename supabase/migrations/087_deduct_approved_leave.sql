-- Migration 087: reduce the leave balance when leave is approved

CREATE OR REPLACE FUNCTION public.deduct_approved_leave()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    b RECORD;
BEGIN
    SELECT lb.leave_balance_id, lb.remaining_balance INTO b
    FROM public.staff_leave_balances lb
    JOIN public.academic_years y ON y.academic_year_id = lb.academic_year_id
    WHERE lb.tenant_id = NEW.tenant_id AND lb.staff_id = NEW.staff_id
      AND lb.leave_type_id = NEW.leave_type_id AND lb.is_deleted = FALSE
      AND NEW.start_date BETWEEN y.start_date AND y.end_date
    FOR UPDATE OF lb;

    -- Leave types without a balance (for example unpaid leave) are not counted
    IF FOUND THEN
        IF b.remaining_balance < NEW.total_leave_days THEN
            RAISE EXCEPTION 'Not enough leave balance';
        END IF;
        UPDATE public.staff_leave_balances
        SET used_days = used_days + NEW.total_leave_days
        WHERE leave_balance_id = b.leave_balance_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_deduct_approved_leave
AFTER UPDATE OF application_status ON public.staff_leave_applications
FOR EACH ROW
WHEN (OLD.application_status = 'pending' AND NEW.application_status = 'approved')
EXECUTE FUNCTION public.deduct_approved_leave();