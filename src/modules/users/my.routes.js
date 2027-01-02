const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const createAdmin = require("../../config/supabase-admin");

const isId = (v) => /^[0-9a-f-]{36}$/i.test(v || "");
const fail = (res, status, message) => res.status(status).json({ success: false, message });
const ok = (res, data) => res.json({ success: true, message: "Success", data });
const check = ({ data, error }) => { if (error) throw error; return data; };

const studentColumns = "student_id, admission_number, first_name, middle_name, last_name, date_of_birth, gender, blood_group, student_status";

// The user must be an active member of an active school
const member = async (req, res, next) => {
    const schoolId = req.headers["x-school-id"];
    if (!isId(schoolId)) return fail(res, 400, "x-school-id header is required");
    req.admin = createAdmin();
    const membership = check(await req.admin.from("school_memberships").select("membership_id")
        .eq("tenant_id", schoolId).eq("user_id", req.user.user_id)
        .eq("membership_status", "active").eq("is_deleted", false).maybeSingle());
    const school = check(await req.admin.from("schools").select("school_name")
        .eq("tenant_id", schoolId).eq("status", "active").eq("is_deleted", false).maybeSingle());
    if (!membership || !school) return fail(res, 403, "Access denied");
    req.schoolId = schoolId;
    req.schoolName = school.school_name;
    next();
};

const from = (req, table, columns) => req.admin.from(table).select(columns)
    .eq("tenant_id", req.schoolId).eq("is_deleted", false);

// The children linked to the logged-in parent
const childIds = async (req) => {
    const parent = check(await from(req, "guardians", "guardian_id")
        .eq("user_id", req.user.user_id).eq("status", "active").maybeSingle());
    if (!parent) return [];
    const links = check(await from(req, "student_guardians", "student_id")
        .eq("guardian_id", parent.guardian_id).eq("status", "active"));
    return links.map((link) => link.student_id);
};

router.use(requireAuth, member);

// School name and branding, for every portal
router.get("/school", async (req, res) => {
    const settings = check(await from(req, "school_settings",
        "app_name, short_name, logo_url, primary_color, secondary_color, accent_color, language").maybeSingle());
    ok(res, { school_name: req.schoolName, ...settings });
});

router.get("/profile", async (req, res) => {
    const sources = {
        staff: "staff_id, employee_number, first_name, last_name, phone, email, designation, joining_date",
        students: studentColumns,
        guardians: "guardian_id, first_name, last_name, phone, email, address, city"
    };
    for (const [type, columns] of Object.entries(sources)) {
        const record = check(await from(req, type, columns).eq("user_id", req.user.user_id).maybeSingle());
        if (record) return ok(res, { type, ...record });
    }
    ok(res, { type: "user", full_name: req.user.full_name });
});

router.get("/children", async (req, res) => {
    const ids = await childIds(req);
    ok(res, check(await from(req, "students", studentColumns).in("student_id", ids)));
});

// One student: the student themself, or the parent of that child
router.get("/students/:studentId", async (req, res) => {
    const id = req.params.studentId;
    if (!isId(id)) return fail(res, 404, "Student not found");
    const student = check(await from(req, "students", `${studentColumns}, user_id`)
        .eq("student_id", id).maybeSingle());
    const allowed = student && (student.user_id === req.user.user_id
        || (await childIds(req)).includes(student.student_id));
    if (!allowed) return fail(res, 404, "Student not found");

    const enrollments = check(await from(req, "student_enrollments",
        "academic_year_id, class_id, section_id, enrollment_status").eq("student_id", id));
    const { user_id, ...details } = student;
    ok(res, { ...details, enrollments });
});

// The classes a teacher is assigned to
router.get("/classes", async (req, res) => {
    const teacher = check(await from(req, "staff", "staff_id")
        .eq("user_id", req.user.user_id).maybeSingle());
    if (!teacher) return fail(res, 403, "No staff record for this login");
    ok(res, check(await from(req, "teacher_class_subject_assignments",
        "academic_year_id, class_id, section_id, subject_id, is_class_teacher")
        .eq("teacher_staff_id", teacher.staff_id).eq("assignment_status", "active")));
});

module.exports = router;