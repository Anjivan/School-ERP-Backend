-- Migration 084: staff leave access rules

CREATE POLICY vr084_staff_self_select ON public.staff
FOR SELECT TO authenticated
USING (user_id = (SELECT auth.uid()) AND is_deleted = FALSE);

CREATE POLICY vr084_leave_types_member_select ON public.staff_leave_types
FOR SELECT TO authenticated
USING (public.is_active_school_member(tenant_id) AND is_deleted = FALSE);

CREATE POLICY vr084_leave_manage_select ON public.staff_leave_applications
FOR SELECT TO authenticated
USING (public.has_school_permission(tenant_id, 'STAFF.LEAVE.MANAGE') AND is_deleted = FALSE);

CREATE POLICY vr084_leave_manage_update ON public.staff_leave_applications
FOR UPDATE TO authenticated
USING (public.has_school_permission(tenant_id, 'STAFF.LEAVE.MANAGE') AND is_deleted = FALSE)
WITH CHECK (public.has_school_permission(tenant_id, 'STAFF.LEAVE.MANAGE'));

CREATE POLICY vr084_leave_self_cancel ON public.staff_leave_applications
FOR UPDATE TO authenticated
USING (application_status = 'pending' AND EXISTS (
    SELECT 1 FROM public.staff s
    WHERE s.staff_id = staff_leave_applications.staff_id AND s.user_id = (SELECT auth.uid())))
WITH CHECK (application_status = 'cancelled' AND EXISTS (
    SELECT 1 FROM public.staff s
    WHERE s.staff_id = staff_leave_applications.staff_id AND s.user_id = (SELECT auth.uid())));

-- A new application can only start as pending
CREATE POLICY vr084_leave_insert_pending ON public.staff_leave_applications
AS RESTRICTIVE FOR INSERT TO authenticated
WITH CHECK (application_status = 'pending');