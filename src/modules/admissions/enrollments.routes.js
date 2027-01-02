const crud = require("../../shared/crud");
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");
const createAdmin = require("../../config/supabase-admin");

const statuses = ["active", "promoted", "transferred", "withdrawn", "completed"];
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));
const isId = (v) => /^[0-9a-f-]{36}$/i.test(v || "");

const read = (body = {}) => {
    const { student_id, academic_year_id, class_id, section_id,
        enrollment_date, enrollment_status = "active", remarks = null } = body;
    if (!student_id || !academic_year_id || !class_id || !section_id) return null;
    if (!statuses.includes(enrollment_status)) return null;
    const row = { student_id, academic_year_id, class_id, section_id, enrollment_status, remarks };
    if (enrollment_date) {
        if (!isDate(enrollment_date)) return null;
        row.enrollment_date = enrollment_date;
    }
    return row;
};

const router = crud({
    table: "student_enrollments", id: "enrollment_id", read, order: "enrollment_date",
    view: "STUDENTS.VIEW", add: "STUDENTS.CREATE", edit: "STUDENTS.UPDATE"
});

// Move many students to their next class
router.post("/promote", requireAuth, allow("STUDENTS.UPDATE"), async (req, res) => {
    const { student_ids, academic_year_id, class_id, section_id } = req.body || {};
    if (!Array.isArray(student_ids) || !student_ids.length || !student_ids.every(isId)
        || ![academic_year_id, class_id, section_id].every(isId)) {
        return res.status(400).json({ success: false, message: "Choose students, year, class and section" });
    }
    const { data, error } = await createAdmin().rpc("promote_students", {
        p_tenant_id: req.schoolId, p_student_ids: student_ids,
        p_academic_year_id: academic_year_id, p_class_id: class_id,
        p_section_id: section_id, p_user_id: req.user.user_id
    });
    if (error?.code === "23505") {
        return res.status(409).json({ success: false, message: "A student is already enrolled for that year" });
    }
    if (error) throw error;
    res.json({ success: true, message: "Students promoted", data: { count: data } });
});

module.exports = router;