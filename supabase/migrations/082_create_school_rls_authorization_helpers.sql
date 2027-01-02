
-- ============================================================
-- Migration 081: School RLS Authorization Helper Functions
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================
--
-- PURPOSE:
-- 1. Validate active school membership.
-- 2. Validate school roles and permissions.
-- 3. Validate teacher identity and assignments.
-- 4. Validate parent-child relationships.
-- 5. Validate student ownership.
-- 6. Provide reusable student access checks.
-- 7. Prevent RLS recursion through SECURITY DEFINER helpers.
--
-- SECURITY:
-- - Platform and school authorization remain separate.
-- - Platform administrators do not automatically bypass
--   school tenant isolation.
-- - All school checks use auth.uid().
-- - Functions use a fixed search_path.
-- - Only authenticated users receive execution privileges.
--
-- DEPENDENCIES:
-- Migrations 003–008
-- Migration 014: students
-- Migration 015: student_enrollments
-- Migration 016: guardians
-- Migration 017: student_guardians
-- Migration 018: staff
-- Migration 021: teacher_class_subject_assignments
-- Migration 077: platform authorization
-- Migration 078: student login account relationship
-- Migration 079: school role provisioning
-- Migration 080: school permission catalogue
--
-- ============================================================

BEGIN;


-- ============================================================
-- 1. ACTIVE SCHOOL MEMBERSHIP CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_active_school_member(
    p_tenant_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        p_tenant_id IS NOT NULL
        AND auth.uid() IS NOT NULL
        AND EXISTS (
            SELECT 1
            FROM public.user_accounts ua
            JOIN public.school_memberships sm
              ON sm.user_id = ua.user_id
            JOIN public.schools s
              ON s.tenant_id = sm.tenant_id
            WHERE ua.user_id = auth.uid()
              AND ua.account_status = 'active'
              AND ua.is_deleted = FALSE
              AND sm.tenant_id = p_tenant_id
              AND sm.membership_status = 'active'
              AND sm.is_deleted = FALSE
              AND s.status = 'active'
              AND s.is_deleted = FALSE
        );
$$;


-- ============================================================
-- 2. SCHOOL ROLE CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.has_school_role(
    p_tenant_id UUID,
    p_role_code TEXT
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        p_tenant_id IS NOT NULL
        AND p_role_code IS NOT NULL
        AND auth.uid() IS NOT NULL
        AND EXISTS (
            SELECT 1

            FROM public.user_accounts ua

            JOIN public.school_memberships sm
              ON sm.user_id = ua.user_id

            JOIN public.user_role_assignments ura
              ON ura.membership_id = sm.membership_id
             AND ura.tenant_id = sm.tenant_id

            JOIN public.roles r
              ON r.role_id = ura.role_id

            JOIN public.schools s
              ON s.tenant_id = sm.tenant_id

            WHERE ua.user_id = auth.uid()

              AND ua.account_status = 'active'
              AND ua.is_deleted = FALSE

              AND sm.tenant_id = p_tenant_id
              AND sm.membership_status = 'active'
              AND sm.is_deleted = FALSE

              AND s.status = 'active'
              AND s.is_deleted = FALSE

              AND ura.assignment_status = 'active'
              AND ura.is_deleted = FALSE

              AND r.tenant_id = p_tenant_id
              AND r.role_code = UPPER(BTRIM(p_role_code))
              AND r.is_deleted = FALSE
        );
$$;


-- ============================================================
-- 3. SCHOOL PERMISSION CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.has_school_permission(
    p_tenant_id UUID,
    p_permission_code TEXT
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        p_tenant_id IS NOT NULL
        AND p_permission_code IS NOT NULL
        AND auth.uid() IS NOT NULL
        AND EXISTS (
            SELECT 1

            FROM public.user_accounts ua

            JOIN public.school_memberships sm
              ON sm.user_id = ua.user_id

            JOIN public.user_role_assignments ura
              ON ura.membership_id = sm.membership_id
             AND ura.tenant_id = sm.tenant_id

            JOIN public.roles r
              ON r.role_id = ura.role_id

            JOIN public.role_permissions rp
              ON rp.role_id = r.role_id

            JOIN public.permissions p
              ON p.permission_id = rp.permission_id

            JOIN public.schools s
              ON s.tenant_id = sm.tenant_id

            WHERE ua.user_id = auth.uid()

              AND ua.account_status = 'active'
              AND ua.is_deleted = FALSE

              AND sm.tenant_id = p_tenant_id
              AND sm.membership_status = 'active'
              AND sm.is_deleted = FALSE

              AND s.status = 'active'
              AND s.is_deleted = FALSE

              AND ura.assignment_status = 'active'
              AND ura.is_deleted = FALSE

              AND r.tenant_id = p_tenant_id
              AND r.is_deleted = FALSE

              AND rp.is_deleted = FALSE

              AND p.permission_code =
                  UPPER(BTRIM(p_permission_code))

              AND p.is_deleted = FALSE
        );
$$;


-- ============================================================
-- 4. SCHOOL ADMIN CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_school_admin(
    p_tenant_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT public.has_school_role(
        p_tenant_id,
        'SCHOOL_ADMIN'
    );
$$;


-- ============================================================
-- 5. SCHOOL TEACHER IDENTITY CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_school_teacher(
    p_tenant_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        public.has_school_role(
            p_tenant_id,
            'TEACHER'
        )
        AND EXISTS (
            SELECT 1
            FROM public.staff st
            WHERE st.tenant_id = p_tenant_id
              AND st.user_id = auth.uid()
              AND st.employment_status = 'active'
              AND st.is_deleted = FALSE
        );
$$;


-- ============================================================
-- 6. SCHOOL PARENT IDENTITY CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_school_parent(
    p_tenant_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        public.has_school_role(
            p_tenant_id,
            'PARENT'
        )
        AND EXISTS (
            SELECT 1
            FROM public.guardians g
            WHERE g.tenant_id = p_tenant_id
              AND g.user_id = auth.uid()
              AND g.status = 'active'
              AND g.is_deleted = FALSE
        );
$$;


-- ============================================================
-- 7. SCHOOL STUDENT IDENTITY CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_school_student(
    p_tenant_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        public.has_school_role(
            p_tenant_id,
            'STUDENT'
        )
        AND EXISTS (
            SELECT 1
            FROM public.students st
            WHERE st.tenant_id = p_tenant_id
              AND st.user_id = auth.uid()
              AND st.student_status = 'active'
              AND st.is_deleted = FALSE
        );
$$;


-- ============================================================
-- 8. PARENT-CHILD RELATIONSHIP CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_parent_of_student(
    p_tenant_id UUID,
    p_student_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        p_tenant_id IS NOT NULL
        AND p_student_id IS NOT NULL
        AND public.is_school_parent(p_tenant_id)
        AND EXISTS (
            SELECT 1

            FROM public.guardians g

            JOIN public.student_guardians sg
              ON sg.guardian_id = g.guardian_id
             AND sg.tenant_id = g.tenant_id

            JOIN public.students st
              ON st.student_id = sg.student_id
             AND st.tenant_id = sg.tenant_id

            WHERE g.tenant_id = p_tenant_id
              AND g.user_id = auth.uid()
              AND g.status = 'active'
              AND g.is_deleted = FALSE

              AND sg.student_id = p_student_id
              AND sg.status = 'active'
              AND sg.is_deleted = FALSE

              AND st.student_status = 'active'
              AND st.is_deleted = FALSE
        );
$$;


-- ============================================================
-- 9. STUDENT OWNERSHIP CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_own_student(
    p_tenant_id UUID,
    p_student_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        p_tenant_id IS NOT NULL
        AND p_student_id IS NOT NULL
        AND public.is_school_student(p_tenant_id)
        AND EXISTS (
            SELECT 1

            FROM public.students st

            WHERE st.student_id = p_student_id
              AND st.tenant_id = p_tenant_id
              AND st.user_id = auth.uid()
              AND st.student_status = 'active'
              AND st.is_deleted = FALSE
        );
$$;


-- ============================================================
-- 10. TEACHER CLASS AND SUBJECT ASSIGNMENT CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_teacher_assigned_to_class_subject(
    p_tenant_id UUID,
    p_academic_year_id UUID,
    p_class_id UUID,
    p_section_id UUID,
    p_subject_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        p_tenant_id IS NOT NULL
        AND p_academic_year_id IS NOT NULL
        AND p_class_id IS NOT NULL
        AND p_section_id IS NOT NULL
        AND p_subject_id IS NOT NULL

        AND public.is_school_teacher(p_tenant_id)

        AND EXISTS (
            SELECT 1

            FROM public.staff st

            JOIN public.teacher_class_subject_assignments tca
              ON tca.teacher_staff_id = st.staff_id
             AND tca.tenant_id = st.tenant_id

            WHERE st.tenant_id = p_tenant_id
              AND st.user_id = auth.uid()
              AND st.employment_status = 'active'
              AND st.is_deleted = FALSE

              AND tca.academic_year_id = p_academic_year_id
              AND tca.class_id = p_class_id
              AND tca.section_id = p_section_id
              AND tca.subject_id = p_subject_id

              AND tca.assignment_status = 'active'
              AND tca.is_deleted = FALSE

              AND tca.start_date <= CURRENT_DATE
              AND (
                  tca.end_date IS NULL
                  OR tca.end_date >= CURRENT_DATE
              )
        );
$$;


-- ============================================================
-- 11. TEACHER ACCESS TO STUDENT'S CURRENT CLASS
-- ============================================================

CREATE OR REPLACE FUNCTION public.is_teacher_assigned_to_student(
    p_tenant_id UUID,
    p_student_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        p_tenant_id IS NOT NULL
        AND p_student_id IS NOT NULL
        AND public.is_school_teacher(p_tenant_id)

        AND EXISTS (
            SELECT 1

            FROM public.staff st

            JOIN public.teacher_class_subject_assignments tca
              ON tca.teacher_staff_id = st.staff_id
             AND tca.tenant_id = st.tenant_id

            JOIN public.student_enrollments se
              ON se.tenant_id = tca.tenant_id
             AND se.academic_year_id = tca.academic_year_id
             AND se.class_id = tca.class_id
             AND se.section_id = tca.section_id

            JOIN public.students stu
              ON stu.student_id = se.student_id
             AND stu.tenant_id = se.tenant_id

            WHERE st.tenant_id = p_tenant_id
              AND st.user_id = auth.uid()
              AND st.employment_status = 'active'
              AND st.is_deleted = FALSE

              AND stu.student_id = p_student_id
              AND stu.student_status = 'active'
              AND stu.is_deleted = FALSE

              AND se.enrollment_status = 'active'
              AND se.is_deleted = FALSE

              AND tca.assignment_status = 'active'
              AND tca.is_deleted = FALSE

              AND tca.start_date <= CURRENT_DATE
              AND (
                  tca.end_date IS NULL
                  OR tca.end_date >= CURRENT_DATE
              )
        );
$$;


-- ============================================================
-- 12. GENERAL STUDENT RECORD ACCESS CHECK
-- ============================================================

CREATE OR REPLACE FUNCTION public.can_access_student_record(
    p_tenant_id UUID,
    p_student_id UUID
)
RETURNS BOOLEAN
LANGUAGE SQL
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
    SELECT
        public.is_school_admin(p_tenant_id)

        OR public.is_own_student(
            p_tenant_id,
            p_student_id
        )

        OR public.is_parent_of_student(
            p_tenant_id,
            p_student_id
        )

        OR public.is_teacher_assigned_to_student(
            p_tenant_id,
            p_student_id
        );
$$;


-- ============================================================
-- 13. FUNCTION EXECUTION PRIVILEGES
-- ============================================================

-- Remove default public and anonymous execution privileges.

REVOKE ALL ON FUNCTION
public.is_active_school_member(UUID)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.has_school_role(UUID, TEXT)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.has_school_permission(UUID, TEXT)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.is_school_admin(UUID)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.is_school_teacher(UUID)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.is_school_parent(UUID)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.is_school_student(UUID)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.is_parent_of_student(UUID, UUID)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.is_own_student(UUID, UUID)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.is_teacher_assigned_to_class_subject(
    UUID, UUID, UUID, UUID, UUID
)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.is_teacher_assigned_to_student(UUID, UUID)
FROM PUBLIC, anon;

REVOKE ALL ON FUNCTION
public.can_access_student_record(UUID, UUID)
FROM PUBLIC, anon;


-- Authenticated users need to execute these functions
-- from RLS policies.

GRANT EXECUTE ON FUNCTION
public.is_active_school_member(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.has_school_role(UUID, TEXT)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.has_school_permission(UUID, TEXT)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.is_school_admin(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.is_school_teacher(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.is_school_parent(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.is_school_student(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.is_parent_of_student(UUID, UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.is_own_student(UUID, UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.is_teacher_assigned_to_class_subject(
    UUID, UUID, UUID, UUID, UUID
)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.is_teacher_assigned_to_student(UUID, UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
public.can_access_student_record(UUID, UUID)
TO authenticated;


-- ============================================================
-- END OF MIGRATION 081
-- ============================================================

COMMIT;
