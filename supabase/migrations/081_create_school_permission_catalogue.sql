
-- ============================================================
-- Migration 080: School Permission Catalogue
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================
--
-- PURPOSE:
-- 1. Maintain a shared school permission catalogue.
-- 2. Restore previously soft-deleted permissions.
-- 3. Assign default permissions to four school roles.
-- 4. Restore previously soft-deleted role-permission mappings.
-- 5. Automatically provision permissions for new schools.
-- 6. Provision permissions for existing schools.
-- 7. Restrict direct execution of authorization functions.
--
-- DEPENDENCIES:
-- Migration 005: roles
-- Migration 006: permissions
-- Migration 007: role_permissions
-- Migration 079: school role provisioning
--
-- ============================================================

BEGIN;


-- ============================================================
-- SECTION 1: SCHOOL PERMISSION CATALOGUE
-- ============================================================

INSERT INTO public.permissions (
    permission_code,
    permission_name,
    module_code,
    module_name,
    description
)
VALUES

-- DASHBOARD AND PROFILE

('DASHBOARD.VIEW',
 'View Dashboard',
 'DASHBOARD',
 'Dashboard',
 'View role-specific dashboard information.'),

('PROFILE.VIEW',
 'View Own Profile',
 'PROFILE',
 'Profile',
 'View own profile information.'),

('PROFILE.UPDATE',
 'Update Own Profile',
 'PROFILE',
 'Profile',
 'Update permitted own profile fields.'),

('PROFILE.PASSWORD_CHANGE',
 'Change Own Password',
 'PROFILE',
 'Profile',
 'Change own account password.'),


-- USER AND STAFF MANAGEMENT

('USERS.VIEW',
 'View Users',
 'USERS',
 'User Management',
 'View school user accounts.'),

('USERS.CREATE',
 'Create Users',
 'USERS',
 'User Management',
 'Create school user accounts.'),

('USERS.UPDATE',
 'Update Users',
 'USERS',
 'User Management',
 'Update school user accounts.'),

('USERS.DEACTIVATE',
 'Deactivate Users',
 'USERS',
 'User Management',
 'Deactivate school user accounts.'),

('STAFF.VIEW',
 'View Staff',
 'STAFF',
 'Staff',
 'View staff records.'),

('STAFF.CREATE',
 'Create Staff',
 'STAFF',
 'Staff',
 'Create staff records.'),

('STAFF.UPDATE',
 'Update Staff',
 'STAFF',
 'Staff',
 'Update staff records.'),

('STAFF.DELETE',
 'Delete Staff',
 'STAFF',
 'Staff',
 'Soft-delete staff records.'),

('STAFF.ATTENDANCE.MANAGE',
 'Manage Staff Attendance',
 'STAFF',
 'Staff',
 'Manage staff attendance.'),

('STAFF.LEAVE.MANAGE',
 'Manage Staff Leave',
 'STAFF',
 'Staff',
 'Manage staff leave applications and balances.'),


-- STUDENTS AND GUARDIANS

('STUDENTS.VIEW',
 'View Students',
 'STUDENTS',
 'Students',
 'View student records within authorized scope.'),

('STUDENTS.CREATE',
 'Create Students',
 'STUDENTS',
 'Students',
 'Create student records.'),

('STUDENTS.UPDATE',
 'Update Students',
 'STUDENTS',
 'Students',
 'Update student records.'),

('STUDENTS.DELETE',
 'Delete Students',
 'STUDENTS',
 'Students',
 'Soft-delete student records.'),

('GUARDIANS.VIEW',
 'View Guardians',
 'GUARDIANS',
 'Guardians',
 'View guardian records.'),

('GUARDIANS.MANAGE',
 'Manage Guardians',
 'GUARDIANS',
 'Guardians',
 'Create and update guardian relationships.'),


-- ACADEMICS AND TEACHING ASSIGNMENTS

('ACADEMICS.VIEW',
 'View Academics',
 'ACADEMICS',
 'Academics',
 'View academic years, classes, sections and subjects.'),

('ACADEMICS.MANAGE',
 'Manage Academics',
 'ACADEMICS',
 'Academics',
 'Manage academic years, classes, sections and subjects.'),

('ASSIGNMENTS.VIEW',
 'View Teaching Assignments',
 'ASSIGNMENTS',
 'Teaching Assignments',
 'View authorized teacher assignments.'),

('ASSIGNMENTS.MANAGE',
 'Manage Teaching Assignments',
 'ASSIGNMENTS',
 'Teaching Assignments',
 'Manage teacher class and subject assignments.'),


-- TIMETABLE

('TIMETABLE.VIEW',
 'View Timetable',
 'TIMETABLE',
 'Timetable',
 'View timetable within authorized scope.'),

('TIMETABLE.MANAGE',
 'Manage Timetable',
 'TIMETABLE',
 'Timetable',
 'Create and update school timetables.'),


-- ATTENDANCE

('ATTENDANCE.VIEW',
 'View Attendance',
 'ATTENDANCE',
 'Attendance',
 'View attendance within authorized scope.'),

('ATTENDANCE.MARK',
 'Mark Attendance',
 'ATTENDANCE',
 'Attendance',
 'Mark attendance for authorized classes and dates.'),

('ATTENDANCE.UPDATE',
 'Update Attendance',
 'ATTENDANCE',
 'Attendance',
 'Update attendance where permitted by business rules.'),


-- EXAMINATIONS AND RESULTS

('EXAMS.VIEW',
 'View Examinations',
 'EXAMS',
 'Examinations',
 'View examinations and examination schedules.'),

('EXAMS.MANAGE',
 'Manage Examinations',
 'EXAMS',
 'Examinations',
 'Create and manage examinations.'),

('MARKS.VIEW',
 'View Marks',
 'MARKS',
 'Marks and Results',
 'View authorized marks and results.'),

('MARKS.ENTER',
 'Enter Marks',
 'MARKS',
 'Marks and Results',
 'Enter marks for assigned subjects and examinations.'),

('MARKS.UPDATE',
 'Update Marks',
 'MARKS',
 'Marks and Results',
 'Update marks before publication.'),

('RESULTS.PUBLISH',
 'Publish Results',
 'RESULTS',
 'Results',
 'Publish examination results.'),


-- HOMEWORK AND NOTICES

('HOMEWORK.VIEW',
 'View Homework',
 'HOMEWORK',
 'Homework',
 'View homework within authorized scope.'),

('HOMEWORK.MANAGE',
 'Manage Homework',
 'HOMEWORK',
 'Homework',
 'Create and manage assigned homework.'),

('NOTICES.VIEW',
 'View Notices',
 'NOTICES',
 'Notices',
 'View notices within authorized scope.'),

('NOTICES.MANAGE',
 'Manage Notices',
 'NOTICES',
 'Notices',
 'Create, update, publish and delete school notices.'),


-- FEES AND PAYMENTS

('FEES.VIEW',
 'View Fees',
 'FEES',
 'Fees',
 'View fee information within authorized scope.'),

('FEES.MANAGE',
 'Manage Fees',
 'FEES',
 'Fees',
 'Manage fee structures and student fee assignments.'),

('FEES.COLLECT',
 'Collect Fees',
 'FEES',
 'Fees',
 'Record authorized fee payments.'),

('FEES.RECEIPTS.VIEW',
 'View Fee Receipts',
 'FEES',
 'Fees',
 'View authorized fee receipts.'),

('FEES.REFUNDS.MANAGE',
 'Manage Fee Refunds',
 'FEES',
 'Fees',
 'Process and manage authorized fee refunds.'),

('FEES.CONCESSIONS.MANAGE',
 'Manage Fee Concessions',
 'FEES',
 'Fees',
 'Manage fee concessions and approvals.'),


-- TRANSPORT

('TRANSPORT.VIEW',
 'View Transport',
 'TRANSPORT',
 'Transport',
 'View authorized transport information.'),

('TRANSPORT.MANAGE',
 'Manage Transport',
 'TRANSPORT',
 'Transport',
 'Manage vehicles, routes, drivers and assignments.'),


-- REPORTS

('REPORTS.VIEW',
 'View Reports',
 'REPORTS',
 'Reports',
 'View authorized school reports.'),

('REPORTS.EXPORT',
 'Export Reports',
 'REPORTS',
 'Reports',
 'Export authorized reports to supported formats.'),


-- SCHOOL SETTINGS AND COMMUNICATION

('SCHOOL_SETTINGS.VIEW',
 'View School Settings',
 'SCHOOL_SETTINGS',
 'School Settings',
 'View school configuration.'),

('SCHOOL_SETTINGS.UPDATE',
 'Update School Settings',
 'SCHOOL_SETTINGS',
 'School Settings',
 'Update school configuration.'),

('NOTIFICATIONS.VIEW',
 'View Notifications',
 'NOTIFICATIONS',
 'Notifications',
 'View own notifications.'),

('NOTIFICATIONS.MANAGE',
 'Manage Notifications',
 'NOTIFICATIONS',
 'Notifications',
 'Create and manage authorized notifications.'),


-- AUDIT AND RECYCLE BIN

('AUDIT_LOGS.VIEW',
 'View Audit Logs',
 'AUDIT_LOGS',
 'Audit Logs',
 'View authorized school audit logs.'),

('RECYCLE_BIN.VIEW',
 'View Recycle Bin',
 'RECYCLE_BIN',
 'Recycle Bin',
 'View soft-deleted school records.'),

('RECYCLE_BIN.RESTORE',
 'Restore Records',
 'RECYCLE_BIN',
 'Recycle Bin',
 'Restore eligible soft-deleted records.'),

('RECYCLE_BIN.PERMANENT_DELETE',
 'Permanently Delete Records',
 'RECYCLE_BIN',
 'Recycle Bin',
 'Permanently delete eligible records after retention and authorization checks.')


-- Existing permission codes are updated and restored.
-- Existing permission IDs remain unchanged.

ON CONFLICT (permission_code)
DO UPDATE SET
    permission_name = EXCLUDED.permission_name,
    module_code = EXCLUDED.module_code,
    module_name = EXCLUDED.module_name,
    description = EXCLUDED.description,
    is_deleted = FALSE,
    deleted_at = NULL,
    deleted_by = NULL,
    updated_at = NOW();


-- ============================================================
-- SECTION 2: DEFAULT ROLE PERMISSION ASSIGNMENT
-- ============================================================

CREATE OR REPLACE FUNCTION
public.assign_default_school_role_permissions(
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


    -- Ensure standard roles exist.

    PERFORM public.provision_school_default_roles(
        p_tenant_id
    );


    -- Assign permissions according to the school role.

    INSERT INTO public.role_permissions (
        role_id,
        permission_id
    )

    SELECT
        r.role_id,
        p.permission_id

    FROM public.roles r

    CROSS JOIN public.permissions p

    WHERE r.tenant_id = p_tenant_id
      AND r.is_deleted = FALSE
      AND p.is_deleted = FALSE

      AND (

          -- SCHOOL ADMIN: Full school permission catalogue.

          r.role_code = 'SCHOOL_ADMIN'


          -- TEACHER: Assigned teaching and academic functions.

          OR (

              r.role_code = 'TEACHER'

              AND p.permission_code IN (

                  'DASHBOARD.VIEW',

                  'PROFILE.VIEW',
                  'PROFILE.UPDATE',
                  'PROFILE.PASSWORD_CHANGE',

                  'TIMETABLE.VIEW',

                  'ATTENDANCE.VIEW',
                  'ATTENDANCE.MARK',
                  'ATTENDANCE.UPDATE',

                  'EXAMS.VIEW',

                  'MARKS.VIEW',
                  'MARKS.ENTER',
                  'MARKS.UPDATE',

                  'HOMEWORK.VIEW',
                  'HOMEWORK.MANAGE',

                  'NOTICES.VIEW',

                  'NOTIFICATIONS.VIEW'

              )
          )


          -- PARENT: Linked children's information only.

          OR (

              r.role_code = 'PARENT'

              AND p.permission_code IN (

                  'DASHBOARD.VIEW',

                  'PROFILE.VIEW',
                  'PROFILE.PASSWORD_CHANGE',

                  'ATTENDANCE.VIEW',

                  'TIMETABLE.VIEW',

                  'MARKS.VIEW',

                  'HOMEWORK.VIEW',

                  'NOTICES.VIEW',

                  'FEES.VIEW',
                  'FEES.RECEIPTS.VIEW',

                  'NOTIFICATIONS.VIEW'

              )
          )


          -- STUDENT: Own academic information only.

          OR (

              r.role_code = 'STUDENT'

              AND p.permission_code IN (

                  'DASHBOARD.VIEW',

                  'PROFILE.VIEW',
                  'PROFILE.PASSWORD_CHANGE',

                  'ATTENDANCE.VIEW',

                  'TIMETABLE.VIEW',

                  'MARKS.VIEW',

                  'HOMEWORK.VIEW',

                  'NOTICES.VIEW',

                  'FEES.VIEW',
                  'FEES.RECEIPTS.VIEW',

                  'NOTIFICATIONS.VIEW'

              )
          )

      )


    -- Restore an existing soft-deleted mapping rather than
    -- creating a duplicate assignment.

    ON CONFLICT (role_id, permission_id)

    DO UPDATE SET

        is_deleted = FALSE,
        deleted_at = NULL,
        deleted_by = NULL,
        updated_at = NOW();


END;
$$;


-- ============================================================
-- SECTION 3: AUTOMATIC PERMISSION PROVISIONING
-- ============================================================

CREATE OR REPLACE FUNCTION
public.trigger_assign_school_default_permissions()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN

    PERFORM public.assign_default_school_role_permissions(
        NEW.tenant_id
    );

    RETURN NEW;

END;
$$;


-- Avoid duplicate trigger creation if this migration is
-- being reapplied during controlled development.

DROP TRIGGER IF EXISTS
trg_assign_school_default_permissions
ON public.schools;


CREATE TRIGGER trg_assign_school_default_permissions

AFTER INSERT ON public.schools

FOR EACH ROW

EXECUTE FUNCTION
public.trigger_assign_school_default_permissions();


-- ============================================================
-- SECTION 4: EXISTING SCHOOL PROVISIONING
-- ============================================================

DO $$
DECLARE
    school_record RECORD;
BEGIN

    FOR school_record IN

        SELECT tenant_id

        FROM public.schools

        WHERE is_deleted = FALSE

    LOOP

        PERFORM public.assign_default_school_role_permissions(
            school_record.tenant_id
        );

    END LOOP;

END;
$$;


-- ============================================================
-- SECTION 5: FUNCTION EXECUTION SECURITY
-- ============================================================

-- The provisioning functions must not be directly callable
-- by anonymous or authenticated frontend clients.

REVOKE ALL ON FUNCTION
public.assign_default_school_role_permissions(UUID)

FROM PUBLIC, anon, authenticated;


REVOKE ALL ON FUNCTION
public.trigger_assign_school_default_permissions()

FROM PUBLIC, anon, authenticated;


-- ============================================================
-- SECTION 6: DOCUMENTATION
-- ============================================================

COMMENT ON FUNCTION
public.assign_default_school_role_permissions(UUID)

IS
'Internal SECURITY DEFINER function that provisions the default permission mappings for the four standard school roles.';


COMMENT ON FUNCTION
public.trigger_assign_school_default_permissions()

IS
'Internal trigger function that provisions default school role permissions when a new school is registered.';


COMMIT;


-- ============================================================
-- END OF MIGRATION 080
-- ============================================================
