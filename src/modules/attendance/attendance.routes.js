// Daily student attendance for one section
const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));
const today = () => new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Kolkata" });
const fail = (res, status, message) => res.status(status).json({ success: false, message });

// GET /attendance?section_id=...&date=YYYY-MM-DD
router.get("/", requireAuth, allow("ATTENDANCE.VIEW"), async (req, res) => {
    const { section_id, date = today() } = req.query;
    if (!isId(section_id) || !isDate(date)) return fail(res, 400, "section_id and a valid date are required");

    const students = await req.db.from("student_enrollments")
        .select("enrollment_id, student_id, students(first_name, last_name)")
        .eq("tenant_id", req.schoolId).eq("section_id", section_id)
        .eq("enrollment_status", "active").eq("is_deleted", false);
    if (students.error) throw students.error;

    const marked = await req.db.from("student_attendance")
        .select("enrollment_id, attendance_status, remarks")
        .eq("tenant_id", req.schoolId).eq("attendance_date", date).eq("is_deleted", false)
        .in("enrollment_id", students.data.map((s) => s.enrollment_id));
    if (marked.error) throw marked.error;

    const byEnrollment = new Map(marked.data.map((m) => [m.enrollment_id, m]));
    const data = students.data.map((s) => ({
        ...s,
        attendance_status: byEnrollment.get(s.enrollment_id)?.attendance_status ?? null,
        remarks: byEnrollment.get(s.enrollment_id)?.remarks ?? null
    }));
    res.json({ success: true, message: "Success", data });
});

// POST /attendance  { date, records: [{ enrollment_id, attendance_status, remarks }] }
router.post("/", requireAuth, allow("ATTENDANCE.MARK"), async (req, res) => {
    const { date = today(), records } = req.body || {};
    if (!isDate(date) || date > today()) return fail(res, 400, "Enter a valid date that is not in the future");

    const valid = Array.isArray(records) && records.length > 0 && records.length <= 200 &&
        records.every((r) => r && isId(r.enrollment_id) && ["present", "absent"].includes(r.attendance_status));
    if (!valid) return fail(res, 400, "Please check the attendance records");

    const ids = records.map((r) => r.enrollment_id);
    if (new Set(ids).size !== ids.length) return fail(res, 400, "A student appears more than once");

    const found = await req.db.from("student_enrollments")
        .select("enrollment_id, student_id")
        .eq("tenant_id", req.schoolId).eq("enrollment_status", "active")
        .eq("is_deleted", false).in("enrollment_id", ids);
    if (found.error) throw found.error;
    if (found.data.length !== ids.length) return fail(res, 400, "Invalid enrollment_id");

    const studentOf = new Map(found.data.map((e) => [e.enrollment_id, e.student_id]));
    const rows = records.map((r) => ({
        tenant_id: req.schoolId,
        enrollment_id: r.enrollment_id,
        student_id: studentOf.get(r.enrollment_id),
        attendance_date: date,
        attendance_status: r.attendance_status,
        remarks: r.remarks || null,
        recorded_by: req.user.user_id,
        updated_by: req.user.user_id
    }));

    const { data, error } = await req.db.from("student_attendance")
        .upsert(rows, { onConflict: "tenant_id,student_id,attendance_date" })
        .select();
    // 42501: blocked by the database access rules
    if (error?.code === "42501") return fail(res, 403, "You cannot mark attendance for these students or this date");
    if (error) throw error;
    res.json({ success: true, message: "Attendance saved", data });
});

module.exports = router;