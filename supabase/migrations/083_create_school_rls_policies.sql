-- ============================================================
-- Migration 082: School Row-Level Security Policies
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================
--
-- ARCHITECTURE:
-- React -> Node.js/Express -> Supabase using user JWT
--
-- SECURITY:
-- 1. Tenant isolation.
-- 2. Permission-based school administration.
-- 3. Parent-child relationship restrictions.
-- 4. Student self-access restrictions.
-- 5. Teacher assignment restrictions.
-- 6. Sensitive authentication/platform tables deny direct access.
-- 7. No hard DELETE policies.
-- 8. Prevent tenant_id changes.
--
-- DEPENDENCIES: Migrations 001–081.
--
-- ============================================================

BEGIN;

-- ============================================================
-- SECTION 1: PREVENT TENANT OWNERSHIP CHANGES
-- ============================================================

CREATE OR REPLACE FUNCTION public.prevent_tenant_id_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $$
BEGIN
    IF (to_jsonb(OLD) ->> 'tenant_id')
       IS DISTINCT FROM
       (to_jsonb(NEW) ->> 'tenant_id') THEN

        RAISE EXCEPTION
            'Changing tenant ownership is not permitted';

    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.prevent_tenant_id_change()
FROM PUBLIC, anon, authenticated;

DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT table_name
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND column_name = 'tenant_id'
    LOOP
        EXECUTE format(
            'DROP TRIGGER IF EXISTS trg_prevent_tenant_id_change ON public.%I',
            r.table_name
        );

        EXECUTE format(
            'CREATE TRIGGER trg_prevent_tenant_id_change
             BEFORE UPDATE ON public.%I
             FOR EACH ROW
             EXECUTE FUNCTION public.prevent_tenant_id_change()',
            r.table_name
        );
    END LOOP;
END;
$$;


-- ============================================================
-- SECTION 2: SCHOOL AND ACCOUNT FOUNDATION
-- ============================================================

-- A user can read their own account only.
-- Account administration remains an Express-controlled operation.

CREATE POLICY vr082_user_account_select
ON public.user_accounts
FOR SELECT
TO authenticated
USING (
    user_id = (SELECT auth.uid())
);

-- A member can read their own school membership.
-- Authorized user administrators can read school memberships.

CREATE POLICY vr082_membership_select
ON public.school_memberships
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        user_id = (SELECT auth.uid())
        OR public.has_school_permission(
            tenant_id,
            'USERS.VIEW'
        )
    )
);

-- School users can read their own active school record.

CREATE POLICY vr082_school_select
ON public.schools
FOR SELECT
TO authenticated
USING (
    public.is_active_school_member(tenant_id)
    AND is_deleted = FALSE
);

-- School settings.

CREATE POLICY vr082_school_settings_select
ON public.school_settings
FOR SELECT
TO authenticated
USING (
    public.has_school_permission(
        tenant_id,
        'SCHOOL_SETTINGS.VIEW'
    )
    AND is_deleted = FALSE
);

CREATE POLICY vr082_school_settings_update
ON public.school_settings
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(
        tenant_id,
        'SCHOOL_SETTINGS.UPDATE'
    )
    AND is_deleted = FALSE
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'SCHOOL_SETTINGS.UPDATE'
    )
);

-- School roles are readable by active members.
-- Role creation and assignment remain backend-controlled.

CREATE POLICY vr082_roles_select
ON public.roles
FOR SELECT
TO authenticated
USING (
    tenant_id IS NOT NULL
    AND public.is_active_school_member(tenant_id)
    AND is_deleted = FALSE
);

CREATE POLICY vr082_role_permissions_select
ON public.role_permissions
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND EXISTS (
        SELECT 1
        FROM public.roles r
        WHERE r.role_id = role_permissions.role_id
          AND r.tenant_id IS NOT NULL
          AND public.is_active_school_member(r.tenant_id)
          AND r.is_deleted = FALSE
    )
);

CREATE POLICY vr082_user_role_assignments_select
ON public.user_role_assignments
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        EXISTS (
            SELECT 1
            FROM public.school_memberships sm
            WHERE sm.membership_id =
                  user_role_assignments.membership_id
              AND sm.user_id = (SELECT auth.uid())
              AND sm.tenant_id = user_role_assignments.tenant_id
              AND sm.is_deleted = FALSE
        )
        OR public.has_school_permission(
            tenant_id,
            'USERS.VIEW'
        )
    )
);


-- ============================================================
-- SECTION 3: GENERAL TENANT TABLE POLICIES
-- ============================================================
--
-- These policies cover school administration data.
--
-- Teacher, parent and student access is deliberately excluded
-- from this generic section. Their access is defined separately.
--
-- SELECT:
--   Requires the specified VIEW permission.
--
-- INSERT:
--   Requires the specified CREATE/MANAGE permission.
--
-- UPDATE:
--   Requires the specified UPDATE/MANAGE permission.
--
-- No DELETE policy is created.
--
-- Soft-deleted records can be viewed/restored using the
-- Recycle Bin permissions.
--
-- ============================================================

DO $$
DECLARE
    r RECORD;
    portal_exclusion TEXT;
BEGIN

    portal_exclusion :=
        'NOT public.is_school_teacher(tenant_id)
         AND NOT public.is_school_parent(tenant_id)
         AND NOT public.is_school_student(tenant_id)';

    FOR r IN

        SELECT *
        FROM (
            VALUES

            ('academic_years',
             'ACADEMICS.VIEW',
             'ACADEMICS.MANAGE',
             'ACADEMICS.MANAGE'),

            ('classes',
             'ACADEMICS.VIEW',
             'ACADEMICS.MANAGE',
             'ACADEMICS.MANAGE'),

            ('sections',
             'ACADEMICS.VIEW',
             'ACADEMICS.MANAGE',
             'ACADEMICS.MANAGE'),

            ('subjects',
             'ACADEMICS.VIEW',
             'ACADEMICS.MANAGE',
             'ACADEMICS.MANAGE'),

            ('class_subjects',
             'ACADEMICS.VIEW',
             'ACADEMICS.MANAGE',
             'ACADEMICS.MANAGE'),

            ('staff',
             'STAFF.VIEW',
             'STAFF.CREATE',
             'STAFF.UPDATE'),

            ('departments',
             'STAFF.VIEW',
             'STAFF.CREATE',
             'STAFF.UPDATE'),

            ('staff_department_assignments',
             'ASSIGNMENTS.VIEW',
             'ASSIGNMENTS.MANAGE',
             'ASSIGNMENTS.MANAGE'),

            ('teacher_class_subject_assignments',
             'ASSIGNMENTS.VIEW',
             'ASSIGNMENTS.MANAGE',
             'ASSIGNMENTS.MANAGE'),

            ('staff_designations',
             'STAFF.VIEW',
             'STAFF.CREATE',
             'STAFF.UPDATE'),

            ('staff_attendance',
             'STAFF.ATTENDANCE.MANAGE',
             'STAFF.ATTENDANCE.MANAGE',
             'STAFF.ATTENDANCE.MANAGE'),

            ('staff_leave_types',
             'STAFF.LEAVE.MANAGE',
             'STAFF.LEAVE.MANAGE',
             'STAFF.LEAVE.MANAGE'),

            ('staff_leave_balances',
             'STAFF.LEAVE.MANAGE',
             'STAFF.LEAVE.MANAGE',
             'STAFF.LEAVE.MANAGE'),

            ('timetable_periods',
             'TIMETABLE.VIEW',
             'TIMETABLE.MANAGE',
             'TIMETABLE.MANAGE'),

            ('timetables',
             'TIMETABLE.VIEW',
             'TIMETABLE.MANAGE',
             'TIMETABLE.MANAGE'),

            ('timetable_entries',
             'TIMETABLE.VIEW',
             'TIMETABLE.MANAGE',
             'TIMETABLE.MANAGE'),

            ('examination_types',
             'EXAMS.VIEW',
             'EXAMS.MANAGE',
             'EXAMS.MANAGE'),

            ('examinations',
             'EXAMS.VIEW',
             'EXAMS.MANAGE',
             'EXAMS.MANAGE'),

            ('examination_class_sections',
             'EXAMS.VIEW',
             'EXAMS.MANAGE',
             'EXAMS.MANAGE'),

            ('examination_subjects',
             'EXAMS.VIEW',
             'EXAMS.MANAGE',
             'EXAMS.MANAGE'),

            ('examination_grades',
             'EXAMS.VIEW',
             'EXAMS.MANAGE',
             'EXAMS.MANAGE'),

            ('fee_categories',
             'FEES.VIEW',
             'FEES.MANAGE',
             'FEES.MANAGE'),

            ('fee_structures',
             'FEES.VIEW',
             'FEES.MANAGE',
             'FEES.MANAGE'),

            ('fee_structure_items',
             'FEES.VIEW',
             'FEES.MANAGE',
             'FEES.MANAGE'),

            ('school_holidays',
             'ACADEMICS.VIEW',
             'ACADEMICS.MANAGE',
             'ACADEMICS.MANAGE'),

            ('school_working_days',
             'ACADEMICS.VIEW',
             'ACADEMICS.MANAGE',
             'ACADEMICS.MANAGE'),

            ('school_events',
             'NOTICES.VIEW',
             'NOTICES.MANAGE',
             'NOTICES.MANAGE'),

            ('transport_vehicles',
             'TRANSPORT.VIEW',
             'TRANSPORT.MANAGE',
             'TRANSPORT.MANAGE'),

            ('transport_routes',
             'TRANSPORT.VIEW',
             'TRANSPORT.MANAGE',
             'TRANSPORT.MANAGE'),

            ('transport_route_stops',
             'TRANSPORT.VIEW',
             'TRANSPORT.MANAGE',
             'TRANSPORT.MANAGE'),

            ('transport_drivers',
             'TRANSPORT.VIEW',
             'TRANSPORT.MANAGE',
             'TRANSPORT.MANAGE'),

            ('vehicle_driver_assignments',
             'TRANSPORT.VIEW',
             'TRANSPORT.MANAGE',
             'TRANSPORT.MANAGE')

        ) AS p(
            table_name,
            view_permission,
            insert_permission,
            update_permission
        )

    LOOP

        EXECUTE format(
            'CREATE POLICY vr082_select
             ON public.%I
             FOR SELECT
             TO authenticated
             USING (
                 (
                     is_deleted = FALSE
                     AND public.has_school_permission(
                         tenant_id, %L
                     )
                     AND %s
                 )
                 OR
                 (
                     is_deleted = TRUE
                     AND public.has_school_permission(
                         tenant_id,
                         ''RECYCLE_BIN.VIEW''
                     )
                 )
             )',
            r.table_name,
            r.view_permission,
            portal_exclusion
        );

        EXECUTE format(
            'CREATE POLICY vr082_insert
             ON public.%I
             FOR INSERT
             TO authenticated
             WITH CHECK (
                 public.has_school_permission(
                     tenant_id, %L
                 )
                 AND %s
             )',
            r.table_name,
            r.insert_permission,
            portal_exclusion
        );

        EXECUTE format(
            'CREATE POLICY vr082_update
             ON public.%I
             FOR UPDATE
             TO authenticated
             USING (
                 public.has_school_permission(
                     tenant_id, %L
                 )
                 AND %s
                 AND (
                     is_deleted = FALSE
                     OR public.has_school_permission(
                         tenant_id,
                         ''RECYCLE_BIN.RESTORE''
                     )
                 )
             )
             WITH CHECK (
                 public.has_school_permission(
                     tenant_id, %L
                 )
                 AND %s
             )',
            r.table_name,
            r.update_permission,
            portal_exclusion,
            r.update_permission,
            portal_exclusion
        );

    END LOOP;
END;
$$;


-- ============================================================
-- SECTION 4: STUDENTS
-- ============================================================

CREATE POLICY vr082_students_select
ON public.students
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        (
            public.has_school_permission(
                tenant_id,
                'STUDENTS.VIEW'
            )
            AND NOT public.is_school_teacher(tenant_id)
            AND NOT public.is_school_parent(tenant_id)
            AND NOT public.is_school_student(tenant_id)
        )
        OR public.is_own_student(tenant_id, student_id)
        OR public.is_parent_of_student(tenant_id, student_id)
        OR public.is_teacher_assigned_to_student(
            tenant_id,
            student_id
        )
    )
);

CREATE POLICY vr082_students_insert
ON public.students
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'STUDENTS.CREATE'
    )
    AND NOT public.is_school_teacher(tenant_id)
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE POLICY vr082_students_update
ON public.students
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(
        tenant_id,
        'STUDENTS.UPDATE'
    )
    AND NOT public.is_school_teacher(tenant_id)
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
    AND is_deleted = FALSE
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'STUDENTS.UPDATE'
    )
);


-- ============================================================
-- SECTION 5: STUDENT ENROLLMENTS
-- ============================================================

CREATE POLICY vr082_enrollments_select
ON public.student_enrollments
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        (
            public.has_school_permission(
                tenant_id,
                'STUDENTS.VIEW'
            )
            AND NOT public.is_school_teacher(tenant_id)
            AND NOT public.is_school_parent(tenant_id)
            AND NOT public.is_school_student(tenant_id)
        )
        OR public.can_access_student_record(
            tenant_id,
            student_id
        )
    )
);

CREATE POLICY vr082_enrollments_insert
ON public.student_enrollments
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'STUDENTS.CREATE'
    )
    AND NOT public.is_school_teacher(tenant_id)
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE POLICY vr082_enrollments_update
ON public.student_enrollments
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(
        tenant_id,
        'STUDENTS.UPDATE'
    )
    AND NOT public.is_school_teacher(tenant_id)
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
    AND is_deleted = FALSE
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'STUDENTS.UPDATE'
    )
);


-- ============================================================
-- SECTION 6: GUARDIANS AND STUDENT-GUARDIAN RELATIONSHIPS
-- ============================================================

CREATE POLICY vr082_guardians_select
ON public.guardians
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        (
            public.has_school_permission(
                tenant_id,
                'GUARDIANS.VIEW'
            )
            AND NOT public.is_school_parent(tenant_id)
        )
        OR user_id = (SELECT auth.uid())
    )
);

CREATE POLICY vr082_guardians_insert
ON public.guardians
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'GUARDIANS.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
);

CREATE POLICY vr082_guardians_update
ON public.guardians
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(
        tenant_id,
        'GUARDIANS.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND is_deleted = FALSE
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'GUARDIANS.MANAGE'
    )
);

CREATE POLICY vr082_student_guardians_select
ON public.student_guardians
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        (
            public.has_school_permission(
                tenant_id,
                'GUARDIANS.VIEW'
            )
            AND NOT public.is_school_parent(tenant_id)
        )
        OR public.is_parent_of_student(
            tenant_id,
            student_id
        )
        OR public.is_own_student(
            tenant_id,
            student_id
        )
    )
);

CREATE POLICY vr082_student_guardians_insert
ON public.student_guardians
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'GUARDIANS.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
);

CREATE POLICY vr082_student_guardians_update
ON public.student_guardians
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(
        tenant_id,
        'GUARDIANS.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND is_deleted = FALSE
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'GUARDIANS.MANAGE'
    )
);


-- ============================================================
-- SECTION 7: STAFF SELF-ACCESS
-- ============================================================

CREATE POLICY vr082_staff_self_select
ON public.staff
FOR SELECT
TO authenticated
USING (
    user_id = (SELECT auth.uid())
    AND is_deleted = FALSE
);

CREATE POLICY vr082_staff_attendance_self_select
ON public.staff_attendance
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND EXISTS (
        SELECT 1
        FROM public.staff st
        WHERE st.staff_id = staff_attendance.staff_id
          AND st.tenant_id = staff_attendance.tenant_id
          AND st.user_id = (SELECT auth.uid())
          AND st.is_deleted = FALSE
    )
);

CREATE POLICY vr082_staff_leave_self_select
ON public.staff_leave_applications
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND EXISTS (
        SELECT 1
        FROM public.staff st
        WHERE st.staff_id =
              staff_leave_applications.staff_id
          AND st.tenant_id =
              staff_leave_applications.tenant_id
          AND st.user_id = (SELECT auth.uid())
          AND st.is_deleted = FALSE
    )
);

CREATE POLICY vr082_staff_leave_self_insert
ON public.staff_leave_applications
FOR INSERT
TO authenticated
WITH CHECK (
    EXISTS (
        SELECT 1
        FROM public.staff st
        WHERE st.staff_id =
              staff_leave_applications.staff_id
          AND st.tenant_id =
              staff_leave_applications.tenant_id
          AND st.user_id = (SELECT auth.uid())
          AND st.employment_status = 'active'
          AND st.is_deleted = FALSE
    )
);

CREATE POLICY vr082_staff_leave_balance_self_select
ON public.staff_leave_balances
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND EXISTS (
        SELECT 1
        FROM public.staff st
        WHERE st.staff_id =
              staff_leave_balances.staff_id
          AND st.tenant_id =
              staff_leave_balances.tenant_id
          AND st.user_id = (SELECT auth.uid())
          AND st.is_deleted = FALSE
    )
);


-- ============================================================
-- SECTION 8: STUDENT ATTENDANCE
-- ============================================================

CREATE POLICY vr082_student_attendance_select
ON public.student_attendance
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'ATTENDANCE.VIEW'
    )
    AND public.can_access_student_record(
        tenant_id,
        student_id
    )
);

-- School administrators and authorized teachers can mark
-- attendance. Teachers are restricted to their assigned
-- students and the current date.

CREATE POLICY vr082_student_attendance_insert
ON public.student_attendance
FOR INSERT
TO authenticated
WITH CHECK (
    (
        public.has_school_permission(
            tenant_id,
            'ATTENDANCE.MARK'
        )
        AND public.is_school_admin(tenant_id)
    )
    OR
    (
        public.has_school_permission(
            tenant_id,
            'ATTENDANCE.MARK'
        )
        AND public.is_teacher_assigned_to_student(
            tenant_id,
            student_id
        )
        AND attendance_date = CURRENT_DATE
    )
);

CREATE POLICY vr082_student_attendance_update
ON public.student_attendance
FOR UPDATE
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        (
            public.has_school_permission(
                tenant_id,
                'ATTENDANCE.UPDATE'
            )
            AND public.is_school_admin(tenant_id)
        )
        OR
        (
            public.has_school_permission(
                tenant_id,
                'ATTENDANCE.UPDATE'
            )
            AND public.is_teacher_assigned_to_student(
                tenant_id,
                student_id
            )
            AND attendance_date = CURRENT_DATE
        )
    )
)
WITH CHECK (
    (
        public.has_school_permission(
            tenant_id,
            'ATTENDANCE.UPDATE'
        )
        AND public.is_school_admin(tenant_id)
    )
    OR
    (
        public.has_school_permission(
            tenant_id,
            'ATTENDANCE.UPDATE'
        )
        AND public.is_teacher_assigned_to_student(
            tenant_id,
            student_id
        )
        AND attendance_date = CURRENT_DATE
    )
);


-- ============================================================
-- SECTION 9: TIMETABLE ACCESS
-- ============================================================

CREATE POLICY vr082_timetables_portal_select
ON public.timetables
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'TIMETABLE.VIEW'
    )
    AND (
        public.is_school_admin(tenant_id)

        OR EXISTS (
            SELECT 1
            FROM public.student_enrollments se
            WHERE se.tenant_id = timetables.tenant_id
              AND se.class_id = timetables.class_id
              AND se.section_id = timetables.section_id
              AND se.academic_year_id =
                  timetables.academic_year_id
              AND se.enrollment_status = 'active'
              AND se.is_deleted = FALSE
              AND public.can_access_student_record(
                  se.tenant_id,
                  se.student_id
              )
        )

        OR EXISTS (
            SELECT 1
            FROM public.teacher_class_subject_assignments tca
            JOIN public.staff st
              ON st.staff_id = tca.teacher_staff_id
             AND st.tenant_id = tca.tenant_id
            WHERE tca.tenant_id = timetables.tenant_id
              AND tca.class_id = timetables.class_id
              AND tca.section_id = timetables.section_id
              AND tca.academic_year_id =
                  timetables.academic_year_id
              AND st.user_id = (SELECT auth.uid())
              AND st.is_deleted = FALSE
              AND tca.assignment_status = 'active'
              AND tca.is_deleted = FALSE
        )
    )
);

CREATE POLICY vr082_timetable_entries_portal_select
ON public.timetable_entries
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'TIMETABLE.VIEW'
    )
    AND EXISTS (
        SELECT 1
        FROM public.timetables tt
        WHERE tt.timetable_id =
              timetable_entries.timetable_id
          AND tt.tenant_id = timetable_entries.tenant_id
          AND tt.is_deleted = FALSE
          AND (
              public.is_school_admin(tt.tenant_id)

              OR EXISTS (
                  SELECT 1
                  FROM public.student_enrollments se
                  WHERE se.tenant_id = tt.tenant_id
                    AND se.class_id = tt.class_id
                    AND se.section_id = tt.section_id
                    AND se.academic_year_id =
                        tt.academic_year_id
                    AND se.enrollment_status = 'active'
                    AND se.is_deleted = FALSE
                    AND public.can_access_student_record(
                        se.tenant_id,
                        se.student_id
                    )
              )

              OR EXISTS (
                  SELECT 1
                  FROM public.teacher_class_subject_assignments tca
                  JOIN public.staff st
                    ON st.staff_id = tca.teacher_staff_id
                   AND st.tenant_id = tca.tenant_id
                  WHERE tca.teacher_assignment_id =
                        timetable_entries.teacher_assignment_id
                    AND tca.tenant_id = tt.tenant_id
                    AND st.user_id = (SELECT auth.uid())
                    AND st.is_deleted = FALSE
                    AND tca.assignment_status = 'active'
                    AND tca.is_deleted = FALSE
              )
          )
    )
);


-- ============================================================
-- SECTION 10: EXAMINATION RESULTS
-- ============================================================

CREATE POLICY vr082_examination_results_select
ON public.examination_results
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'MARKS.VIEW'
    )
    AND public.can_access_student_record(
        tenant_id,
        student_id
    )
);

-- Teacher marks entry is restricted to the teacher's
-- assigned subject, class, section and academic year.
-- Published examination results cannot be edited by teachers.

CREATE POLICY vr082_examination_results_insert
ON public.examination_results
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'MARKS.ENTER'
    )
    AND EXISTS (
        SELECT 1
        FROM public.examination_subjects es
        JOIN public.examination_class_sections ecs
          ON ecs.examination_class_section_id =
             es.examination_class_section_id
         AND ecs.tenant_id = es.tenant_id
        JOIN public.examinations ex
          ON ex.examination_id = ecs.examination_id
         AND ex.tenant_id = ecs.tenant_id
        JOIN public.student_enrollments se
          ON se.student_id = examination_results.student_id
         AND se.tenant_id = examination_results.tenant_id
         AND se.class_id = ecs.class_id
         AND se.section_id = ecs.section_id
         AND se.academic_year_id = ex.academic_year_id
        WHERE es.examination_subject_id =
              examination_results.examination_subject_id
          AND es.tenant_id = examination_results.tenant_id
          AND se.enrollment_id =
              examination_results.enrollment_id
          AND se.enrollment_status = 'active'
          AND se.is_deleted = FALSE
          AND es.is_deleted = FALSE
          AND ecs.is_deleted = FALSE
          AND ex.is_deleted = FALSE
          AND ex.results_published = FALSE
          AND (
             public.is_school_admin(examination_results.tenant_id)
              OR EXISTS (
                  SELECT 1
                  FROM public.teacher_class_subject_assignments tca
                  JOIN public.staff st
                    ON st.staff_id = tca.teacher_staff_id
                   AND st.tenant_id = tca.tenant_id
                  WHERE tca.tenant_id =
                        examination_results.tenant_id
                    AND tca.academic_year_id =
                        ex.academic_year_id
                    AND tca.class_id = ecs.class_id
                    AND tca.section_id = ecs.section_id
                    AND tca.subject_id = es.subject_id
                    AND tca.assignment_status = 'active'
                    AND tca.is_deleted = FALSE
                    AND st.user_id = (SELECT auth.uid())
                    AND st.is_deleted = FALSE
                    AND tca.start_date <= CURRENT_DATE
                    AND (
                        tca.end_date IS NULL
                        OR tca.end_date >= CURRENT_DATE
                    )
              )
          )
    )
);

CREATE POLICY vr082_examination_results_update
ON public.examination_results
FOR UPDATE
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'MARKS.UPDATE'
    )
    AND EXISTS (
        SELECT 1
        FROM public.examination_subjects es
        JOIN public.examination_class_sections ecs
          ON ecs.examination_class_section_id =
             es.examination_class_section_id
         AND ecs.tenant_id = es.tenant_id
        JOIN public.examinations ex
          ON ex.examination_id = ecs.examination_id
         AND ex.tenant_id = ecs.tenant_id
        WHERE es.examination_subject_id =
              examination_results.examination_subject_id
          AND es.tenant_id = examination_results.tenant_id
          AND ex.results_published = FALSE
          AND es.is_deleted = FALSE
          AND ecs.is_deleted = FALSE
          AND ex.is_deleted = FALSE
          AND (
              public.is_school_admin(examination_results.tenant_id)
              OR EXISTS (
                  SELECT 1
                  FROM public.teacher_class_subject_assignments tca
                  JOIN public.staff st
                    ON st.staff_id = tca.teacher_staff_id
                   AND st.tenant_id = tca.tenant_id
                  WHERE tca.tenant_id =
                        examination_results.tenant_id
                    AND tca.academic_year_id =
                        ex.academic_year_id
                    AND tca.class_id = ecs.class_id
                    AND tca.section_id = ecs.section_id
                    AND tca.subject_id = es.subject_id
                    AND tca.assignment_status = 'active'
                    AND tca.is_deleted = FALSE
                    AND st.user_id = (SELECT auth.uid())
                    AND st.is_deleted = FALSE
                    AND tca.start_date <= CURRENT_DATE
                    AND (
                        tca.end_date IS NULL
                        OR tca.end_date >= CURRENT_DATE
                    )
              )
          )
    )
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'MARKS.UPDATE'
    )
);


CREATE POLICY vr082_examination_report_remarks_select
ON public.examination_report_remarks
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'MARKS.VIEW'
    )
    AND public.can_access_student_record(
        tenant_id,
        student_id
    )
);


-- ============================================================
-- SECTION 11: HOMEWORK
-- ============================================================

CREATE POLICY vr082_homework_select
ON public.homework
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND publication_status = 'published'
    AND public.has_school_permission(
        tenant_id,
        'HOMEWORK.VIEW'
    )
    AND (
        public.is_school_admin(tenant_id)

        OR EXISTS (
            SELECT 1
            FROM public.student_enrollments se
            WHERE se.tenant_id = homework.tenant_id
              AND se.class_id = homework.class_id
              AND se.section_id = homework.section_id
              AND se.academic_year_id =
                  homework.academic_year_id
              AND se.enrollment_status = 'active'
              AND se.is_deleted = FALSE
              AND public.can_access_student_record(
                  se.tenant_id,
                  se.student_id
              )
        )

        OR EXISTS (
            SELECT 1
            FROM public.teacher_class_subject_assignments tca
            JOIN public.staff st
              ON st.staff_id = tca.teacher_staff_id
             AND st.tenant_id = tca.tenant_id
            WHERE tca.teacher_assignment_id =
                  homework.teacher_assignment_id
              AND tca.tenant_id = homework.tenant_id
              AND st.user_id = (SELECT auth.uid())
              AND st.is_deleted = FALSE
              AND tca.assignment_status = 'active'
              AND tca.is_deleted = FALSE
        )
    )
);

CREATE POLICY vr082_homework_insert
ON public.homework
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'HOMEWORK.MANAGE'
    )
    AND EXISTS (
        SELECT 1
        FROM public.teacher_class_subject_assignments tca
        JOIN public.staff st
          ON st.staff_id = tca.teacher_staff_id
         AND st.tenant_id = tca.tenant_id
        WHERE tca.teacher_assignment_id =
              homework.teacher_assignment_id
          AND tca.tenant_id = homework.tenant_id
          AND st.user_id = (SELECT auth.uid())
          AND st.is_deleted = FALSE
          AND tca.assignment_status = 'active'
          AND tca.is_deleted = FALSE
    )
);

CREATE POLICY vr082_homework_update
ON public.homework
FOR UPDATE
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'HOMEWORK.MANAGE'
    )
    AND EXISTS (
        SELECT 1
        FROM public.teacher_class_subject_assignments tca
        JOIN public.staff st
          ON st.staff_id = tca.teacher_staff_id
         AND st.tenant_id = tca.tenant_id
        WHERE tca.teacher_assignment_id =
              homework.teacher_assignment_id
          AND tca.tenant_id = homework.tenant_id
          AND st.user_id = (SELECT auth.uid())
          AND st.is_deleted = FALSE
          AND tca.assignment_status = 'active'
          AND tca.is_deleted = FALSE
    )
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'HOMEWORK.MANAGE'
    )
);


-- ============================================================
-- SECTION 12: SCHOOL NOTICES
-- ============================================================

CREATE POLICY vr082_notices_select
ON public.school_notices
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND publication_status = 'published'
    AND public.has_school_permission(
        tenant_id,
        'NOTICES.VIEW'
    )
    AND (
        -- School-wide notices.

        (
            class_id IS NULL
            AND section_id IS NULL
        )

        OR public.is_school_admin(tenant_id)

        -- Parent/student class and section scope.

        OR EXISTS (
            SELECT 1
            FROM public.student_enrollments se
            WHERE se.tenant_id = school_notices.tenant_id
              AND se.class_id = school_notices.class_id
              AND (
                  school_notices.section_id IS NULL
                  OR se.section_id = school_notices.section_id
              )
              AND se.enrollment_status = 'active'
              AND se.is_deleted = FALSE
              AND public.can_access_student_record(
                  se.tenant_id,
                  se.student_id
              )
        )

        -- Teacher assignment scope.

        OR EXISTS (
            SELECT 1
            FROM public.teacher_class_subject_assignments tca
            JOIN public.staff st
              ON st.staff_id = tca.teacher_staff_id
             AND st.tenant_id = tca.tenant_id
            WHERE tca.tenant_id = school_notices.tenant_id
              AND tca.class_id = school_notices.class_id
              AND (
                  school_notices.section_id IS NULL
                  OR tca.section_id = school_notices.section_id
              )
              AND st.user_id = (SELECT auth.uid())
              AND st.is_deleted = FALSE
              AND tca.assignment_status = 'active'
              AND tca.is_deleted = FALSE
        )
    )
);

CREATE POLICY vr082_notices_insert
ON public.school_notices
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'NOTICES.MANAGE'
    )
    AND public.is_school_admin(tenant_id)
);

CREATE POLICY vr082_notices_update
ON public.school_notices
FOR UPDATE
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'NOTICES.MANAGE'
    )
    AND public.is_school_admin(tenant_id)
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'NOTICES.MANAGE'
    )
    AND public.is_school_admin(tenant_id)
);


-- ============================================================
-- SECTION 13: FEE RECORDS
-- ============================================================
--
-- Parents and students may read their own linked fee records.
-- Fee creation and management are restricted to authorized
-- school finance users.
--
-- Gateway transaction details are not exposed to parent/student
-- clients through direct table policies.
--
-- ============================================================

CREATE POLICY vr082_student_fee_assignments_select
ON public.student_fee_assignments
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.VIEW'
    )
    AND EXISTS (
        SELECT 1
        FROM public.student_enrollments se
        WHERE se.enrollment_id =
              student_fee_assignments.enrollment_id
          AND se.tenant_id =
              student_fee_assignments.tenant_id
          AND se.is_deleted = FALSE
          AND public.can_access_student_record(
              se.tenant_id,
              se.student_id
          )
    )
);

CREATE POLICY vr082_student_fee_assignments_insert
ON public.student_fee_assignments
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'FEES.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE POLICY vr082_student_fee_assignments_update
ON public.student_fee_assignments
FOR UPDATE
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'FEES.MANAGE'
    )
);


CREATE POLICY vr082_fee_installments_select
ON public.fee_installments
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.VIEW'
    )
    AND EXISTS (
        SELECT 1
        FROM public.student_fee_assignments sfa
        JOIN public.student_enrollments se
          ON se.enrollment_id = sfa.enrollment_id
         AND se.tenant_id = sfa.tenant_id
        WHERE sfa.student_fee_assignment_id =
              fee_installments.student_fee_assignment_id
          AND sfa.tenant_id = fee_installments.tenant_id
          AND sfa.is_deleted = FALSE
          AND se.is_deleted = FALSE
          AND public.can_access_student_record(
              se.tenant_id,
              se.student_id
          )
    )
);

CREATE POLICY vr082_fee_assignment_items_select
ON public.student_fee_assignment_items
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.VIEW'
    )
    AND EXISTS (
        SELECT 1
        FROM public.student_fee_assignments sfa
        JOIN public.student_enrollments se
          ON se.enrollment_id = sfa.enrollment_id
         AND se.tenant_id = sfa.tenant_id
        WHERE sfa.student_fee_assignment_id =
              student_fee_assignment_items.student_fee_assignment_id
          AND sfa.tenant_id =
              student_fee_assignment_items.tenant_id
          AND sfa.is_deleted = FALSE
          AND se.is_deleted = FALSE
          AND public.can_access_student_record(
              se.tenant_id,
              se.student_id
          )
    )
);

CREATE POLICY vr082_fee_payments_select
ON public.fee_payments
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.VIEW'
    )
    AND EXISTS (
        SELECT 1
        FROM public.student_fee_assignments sfa
        JOIN public.student_enrollments se
          ON se.enrollment_id = sfa.enrollment_id
         AND se.tenant_id = sfa.tenant_id
        WHERE sfa.student_fee_assignment_id =
              fee_payments.student_fee_assignment_id
          AND sfa.tenant_id = fee_payments.tenant_id
          AND sfa.is_deleted = FALSE
          AND se.is_deleted = FALSE
          AND public.can_access_student_record(
              se.tenant_id,
              se.student_id
          )
    )
);

CREATE POLICY vr082_fee_payments_insert
ON public.fee_payments
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'FEES.COLLECT'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE POLICY vr082_fee_payment_allocations_select
ON public.fee_payment_allocations
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.VIEW'
    )
    AND EXISTS (
        SELECT 1
        FROM public.fee_payments fp
        JOIN public.student_fee_assignments sfa
          ON sfa.student_fee_assignment_id =
             fp.student_fee_assignment_id
         AND sfa.tenant_id = fp.tenant_id
        JOIN public.student_enrollments se
          ON se.enrollment_id = sfa.enrollment_id
         AND se.tenant_id = sfa.tenant_id
        WHERE fp.payment_id =
              fee_payment_allocations.payment_id
          AND fp.tenant_id =
              fee_payment_allocations.tenant_id
          AND fp.is_deleted = FALSE
          AND sfa.is_deleted = FALSE
          AND se.is_deleted = FALSE
          AND public.can_access_student_record(
              se.tenant_id,
              se.student_id
          )
    )
);

CREATE POLICY vr082_fee_payment_allocations_insert
ON public.fee_payment_allocations
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'FEES.COLLECT'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE POLICY vr082_fee_receipts_select
ON public.fee_receipts
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.RECEIPTS.VIEW'
    )
    AND EXISTS (
        SELECT 1
        FROM public.fee_payments fp
        JOIN public.student_fee_assignments sfa
          ON sfa.student_fee_assignment_id =
             fp.student_fee_assignment_id
         AND sfa.tenant_id = fp.tenant_id
        JOIN public.student_enrollments se
          ON se.enrollment_id = sfa.enrollment_id
         AND se.tenant_id = sfa.tenant_id
        WHERE fp.payment_id = fee_receipts.payment_id
          AND fp.tenant_id = fee_receipts.tenant_id
          AND fp.is_deleted = FALSE
          AND sfa.is_deleted = FALSE
          AND se.is_deleted = FALSE
          AND public.can_access_student_record(
              se.tenant_id,
              se.student_id
          )
    )
);

CREATE POLICY vr082_fee_receipts_insert
ON public.fee_receipts
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'FEES.COLLECT'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE POLICY vr082_fee_concessions_select
ON public.fee_concessions
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.VIEW'
    )
    AND EXISTS (
        SELECT 1
        FROM public.student_enrollments se
        WHERE se.enrollment_id =
              fee_concessions.enrollment_id
          AND se.tenant_id = fee_concessions.tenant_id
          AND se.is_deleted = FALSE
          AND public.can_access_student_record(
              se.tenant_id,
              se.student_id
          )
    )
);

CREATE POLICY vr082_fee_concessions_insert
ON public.fee_concessions
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'FEES.CONCESSIONS.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE POLICY vr082_fee_concessions_update
ON public.fee_concessions
FOR UPDATE
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.CONCESSIONS.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'FEES.CONCESSIONS.MANAGE'
    )
);

CREATE POLICY vr082_fee_refunds_select
ON public.fee_refunds
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.VIEW'
    )
    AND EXISTS (
        SELECT 1
        FROM public.fee_payments fp
        JOIN public.student_fee_assignments sfa
          ON sfa.student_fee_assignment_id =
             fp.student_fee_assignment_id
         AND sfa.tenant_id = fp.tenant_id
        JOIN public.student_enrollments se
          ON se.enrollment_id = sfa.enrollment_id
         AND se.tenant_id = sfa.tenant_id
        WHERE fp.payment_id = fee_refunds.payment_id
          AND fp.tenant_id = fee_refunds.tenant_id
          AND fp.is_deleted = FALSE
          AND sfa.is_deleted = FALSE
          AND se.is_deleted = FALSE
          AND public.can_access_student_record(
              se.tenant_id,
              se.student_id
          )
    )
);

CREATE POLICY vr082_fee_refunds_insert
ON public.fee_refunds
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'FEES.REFUNDS.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE POLICY vr082_fee_refunds_update
ON public.fee_refunds
FOR UPDATE
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'FEES.REFUNDS.MANAGE'
    )
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'FEES.REFUNDS.MANAGE'
    )
);


-- ============================================================
-- SECTION 14: STUDENT DOCUMENTS
-- ============================================================

CREATE POLICY vr082_student_documents_select
ON public.student_documents
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        (
            public.has_school_permission(
                tenant_id,
                'STUDENTS.VIEW'
            )
            AND NOT public.is_school_teacher(tenant_id)
            AND NOT public.is_school_parent(tenant_id)
            AND NOT public.is_school_student(tenant_id)
        )
        OR public.is_own_student(tenant_id, student_id)
        OR public.is_parent_of_student(
            tenant_id,
            student_id
        )
    )
);

CREATE POLICY vr082_student_documents_insert
ON public.student_documents
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'STUDENTS.UPDATE'
    )
    AND NOT public.is_school_teacher(tenant_id)
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
);

CREATE POLICY vr082_student_documents_update
ON public.student_documents
FOR UPDATE
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'STUDENTS.UPDATE'
    )
    AND NOT public.is_school_teacher(tenant_id)
    AND NOT public.is_school_parent(tenant_id)
    AND NOT public.is_school_student(tenant_id)
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'STUDENTS.UPDATE'
    )
);


-- ============================================================
-- SECTION 15: STAFF DOCUMENTS
-- ============================================================

CREATE POLICY vr082_staff_documents_select
ON public.staff_documents
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        (
            public.has_school_permission(
                tenant_id,
                'STAFF.VIEW'
            )
            AND NOT public.is_school_teacher(tenant_id)
        )
        OR EXISTS (
            SELECT 1
            FROM public.staff st
            WHERE st.staff_id = staff_documents.staff_id
              AND st.tenant_id = staff_documents.tenant_id
              AND st.user_id = (SELECT auth.uid())
              AND st.is_deleted = FALSE
        )
    )
);


-- ============================================================
-- SECTION 16: STUDENT TRANSPORT ASSIGNMENTS
-- ============================================================

CREATE POLICY vr082_student_transport_select
ON public.student_transport_assignments
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND public.has_school_permission(
        tenant_id,
        'TRANSPORT.VIEW'
    )
    AND public.can_access_student_record(
        tenant_id,
        student_id
    )
);


-- ============================================================
-- SECTION 17: NOTIFICATIONS
-- ============================================================

CREATE POLICY vr082_notification_recipients_select
ON public.notification_recipients
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND user_id = (SELECT auth.uid())
);

CREATE POLICY vr082_notification_recipients_update
ON public.notification_recipients
FOR UPDATE
TO authenticated
USING (
    is_deleted = FALSE
    AND user_id = (SELECT auth.uid())
)
WITH CHECK (
    user_id = (SELECT auth.uid())
);

CREATE POLICY vr082_notifications_select
ON public.notifications
FOR SELECT
TO authenticated
USING (
    is_deleted = FALSE
    AND (
        public.has_school_permission(
            tenant_id,
            'NOTIFICATIONS.MANAGE'
        )
        OR EXISTS (
            SELECT 1
            FROM public.notification_recipients nr
            WHERE nr.notification_id =
                  notifications.notification_id
              AND nr.tenant_id = notifications.tenant_id
              AND nr.user_id = (SELECT auth.uid())
              AND nr.is_deleted = FALSE
        )
    )
);

CREATE POLICY vr082_notifications_insert
ON public.notifications
FOR INSERT
TO authenticated
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'NOTIFICATIONS.MANAGE'
    )
);

CREATE POLICY vr082_notifications_update
ON public.notifications
FOR UPDATE
TO authenticated
USING (
    public.has_school_permission(
        tenant_id,
        'NOTIFICATIONS.MANAGE'
    )
    AND is_deleted = FALSE
)
WITH CHECK (
    public.has_school_permission(
        tenant_id,
        'NOTIFICATIONS.MANAGE'
    )
);


-- ============================================================
-- SECTION 18: PUSH SUBSCRIPTIONS
-- ============================================================

CREATE POLICY vr082_push_subscriptions_select
ON public.push_subscriptions
FOR SELECT
TO authenticated
USING (
    user_id = (SELECT auth.uid())
    AND is_deleted = FALSE
);

CREATE POLICY vr082_push_subscriptions_insert
ON public.push_subscriptions
FOR INSERT
TO authenticated
WITH CHECK (
    user_id = (SELECT auth.uid())
    AND public.is_active_school_member(tenant_id)
);

CREATE POLICY vr082_push_subscriptions_update
ON public.push_subscriptions
FOR UPDATE
TO authenticated
USING (
    user_id = (SELECT auth.uid())
    AND is_deleted = FALSE
)
WITH CHECK (
    user_id = (SELECT auth.uid())
);


-- ============================================================
-- SECTION 19: SCHOOL AUDIT LOGS
-- ============================================================

CREATE POLICY vr082_audit_logs_select
ON public.audit_logs
FOR SELECT
TO authenticated
USING (
    public.has_school_permission(
        tenant_id,
        'AUDIT_LOGS.VIEW'
    )
);

-- No INSERT, UPDATE or DELETE policies.
-- Audit log writes must be performed through controlled
-- backend operations.


-- ============================================================
-- SECTION 20: SENSITIVE TABLES
-- ============================================================
--
-- The following tables intentionally receive NO direct
-- authenticated-user policies in this migration:
--
-- platform_admin_accounts
-- platform_roles
-- platform_permissions
-- platform_role_permissions
-- platform_admin_role_assignments
-- platform_security_guard
--
-- user_sessions
-- user_two_factor_auth
-- two_factor_backup_codes
-- login_attempts
-- trusted_devices
-- password_history
--
-- online_payment_transactions
--
-- They remain inaccessible to ordinary authenticated
-- school-user database queries through RLS.
--
-- Platform and sensitive backend operations require separate
-- authorization in Express.
--
-- ============================================================


-- ============================================================
-- SECTION 21: DOCUMENTATION
-- ============================================================

COMMENT ON FUNCTION public.prevent_tenant_id_change()
IS
'Prevents tenant ownership changes on tenant-scoped records.';

COMMENT ON TABLE public.audit_logs
IS
'Append-only school audit history. Authenticated access is read-only through AUDIT_LOGS.VIEW.';

COMMIT;

-- ============================================================
-- END OF MIGRATION 082
-- ============================================================