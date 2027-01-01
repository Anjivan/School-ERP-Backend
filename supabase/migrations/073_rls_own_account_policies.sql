-- Migration 073: let a logged-in user read their own account,
-- their own school memberships and the schools they belong to.
-- Read only. No insert, update or delete access is given.

GRANT SELECT ON public.user_accounts, public.school_memberships, public.schools
    TO authenticated;

CREATE POLICY user_accounts_select_own
    ON public.user_accounts
    FOR SELECT TO authenticated
    USING (user_id = (SELECT auth.uid()));

CREATE POLICY school_memberships_select_own
    ON public.school_memberships
    FOR SELECT TO authenticated
    USING (user_id = (SELECT auth.uid()) AND is_deleted = FALSE);

CREATE POLICY schools_select_member
    ON public.schools
    FOR SELECT TO authenticated
    USING (
        is_deleted = FALSE
        AND status = 'active'
        AND EXISTS (
            SELECT 1
            FROM public.school_memberships m
            WHERE m.tenant_id = schools.tenant_id
              AND m.user_id = (SELECT auth.uid())
              AND m.membership_status = 'active'
              AND m.is_deleted = FALSE
        )
    );
