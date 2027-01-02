const crud = require("../../shared/crud");
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

const optional = ["middle_name", "last_name", "date_of_birth", "gender", "blood_group", "notes"];
const text = (v) => (typeof v === "string" && v.trim() ? v.trim() : null);
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));

const read = (body = {}) => {
    const row = {
        admission_number: text(body.admission_number),
        first_name: text(body.first_name),
        student_status: body.student_status || "active"
    };
    if (!row.admission_number || !row.first_name) return null;
    if (!["active", "inactive", "withdrawn", "graduated"].includes(row.student_status)) return null;
    for (const key of optional) row[key] = text(body[key]);
    if (row.gender && !["male", "female", "other", "not_specified"].includes(row.gender)) return null;
    if (row.blood_group && !/^(A|B|AB|O)[+-]$/.test(row.blood_group)) return null;
    if (row.date_of_birth && !isDate(row.date_of_birth)) return null;
    if (body.admission_date) {
        if (!isDate(body.admission_date)) return null;
        row.admission_date = body.admission_date;
    }
    return row;
};

const router = crud({
    table: "students", id: "student_id", read, order: "first_name",
    view: "STUDENTS.VIEW", add: "STUDENTS.CREATE", edit: "STUDENTS.UPDATE"
});

// Freeze or unfreeze a student
router.patch("/:id/freeze", requireAuth, allow("STUDENTS.UPDATE"), async (req, res) => {
    const { frozen, reason } = req.body || {};
    if (!/^[0-9a-f-]{36}$/i.test(req.params.id) || typeof frozen !== "boolean") {
        return res.status(400).json({ success: false, message: "frozen must be true or false" });
    }
    const { data, error } = await req.db.from("students").update({
        is_frozen: frozen,
        frozen_reason: frozen ? text(reason) : null,
        frozen_at: frozen ? new Date().toISOString() : null,
        frozen_by: frozen ? req.user.user_id : null,
        updated_by: req.user.user_id
    }).eq("student_id", req.params.id).eq("tenant_id", req.schoolId)
        .eq("is_deleted", false).select().maybeSingle();
    if (error) throw error;
    if (!data) return res.status(404).json({ success: false, message: "Student not found" });
    res.json({ success: true, message: "Saved", data });
});

module.exports = router;