// Homework set by a teacher for one of their own assignments
const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));
const text = (v) => (typeof v === "string" ? v.trim() : "");
const today = () => new Date().toLocaleDateString("en-CA", { timeZone: "Asia/Kolkata" });
const fail = (res, status, message) => res.status(status).json({ success: false, message });

// GET /homework?section_id=...
router.get("/", requireAuth, allow("HOMEWORK.VIEW"), async (req, res) => {
    const { section_id } = req.query;
    if (section_id && !isId(section_id)) return fail(res, 400, "Invalid section_id");

    let query = req.db.from("homework").select()
        .eq("tenant_id", req.schoolId).eq("is_deleted", false)
        .order("homework_date", { ascending: false });
    if (section_id) query = query.eq("section_id", section_id);

    const { data, error } = await query;
    if (error) throw error;
    res.json({ success: true, message: "Success", data });
});

// POST /homework  (published immediately)
router.post("/", requireAuth, allow("HOMEWORK.MANAGE"), async (req, res) => {
    const body = req.body || {};
    const { teacher_assignment_id, homework_date = today(), submission_date = null } = body;
    const homework_title = text(body.homework_title);
    const homework_description = text(body.homework_description);

    if (!isId(teacher_assignment_id)) return fail(res, 400, "teacher_assignment_id is required");
    if (!homework_title || homework_title.length > 200 || !homework_description) {
        return fail(res, 400, "Enter a title and description");
    }
    if (!isDate(homework_date) ||
        (submission_date && (!isDate(submission_date) || submission_date < homework_date))) {
        return fail(res, 400, "Please check the dates");
    }

    // Year, class, section and subject come from the assignment, not from the client
    const found = await req.db.from("teacher_class_subject_assignments")
        .select("academic_year_id, class_id, section_id, subject_id")
        .eq("teacher_assignment_id", teacher_assignment_id)
        .eq("tenant_id", req.schoolId).eq("is_deleted", false).maybeSingle();
    if (found.error) throw found.error;
    if (!found.data) return fail(res, 400, "Invalid teacher_assignment_id");

    const { data, error } = await req.db.from("homework")
        .insert({
            ...found.data,
            tenant_id: req.schoolId,
            teacher_assignment_id,
            homework_title,
            homework_description,
            homework_date,
            submission_date,
            publication_status: "published",
            published_at: new Date().toISOString(),
            published_by: req.user.user_id,
            created_by: req.user.user_id
        })
        .select().single();
    if (error?.code === "42501") return fail(res, 403, "Only the assigned teacher can add this homework");
    if (error) throw error;
    res.status(201).json({ success: true, message: "Homework published", data });
});

module.exports = router;