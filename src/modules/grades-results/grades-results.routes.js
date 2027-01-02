// Marks entry and result publishing
const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const fail = (res, status, message) => res.status(status).json({ success: false, message });

const validMarks = (r) => {
    if (!r || !isId(r.enrollment_id)) return false;
    if (r.result_status === "absent" || r.result_status === "exempted") return r.marks_obtained == null;
    return (r.result_status ?? "present") === "present" &&
        Number.isFinite(r.marks_obtained) && r.marks_obtained >= 0;
};

// GET /results?examination_subject_id=...
router.get("/", requireAuth, allow("MARKS.VIEW"), async (req, res) => {
    const { examination_subject_id } = req.query;
    if (!isId(examination_subject_id)) return fail(res, 400, "examination_subject_id is required");

    const { data, error } = await req.db.from("examination_results")
        .select("*, students(first_name, last_name)")
        .eq("tenant_id", req.schoolId).eq("examination_subject_id", examination_subject_id)
        .eq("is_deleted", false);
    if (error) throw error;
    res.json({ success: true, message: "Success", data });
});

// POST /results  { examination_subject_id, records: [{ enrollment_id, marks_obtained, result_status, remarks }] }
router.post("/", requireAuth, allow("MARKS.ENTER"), async (req, res) => {
    const { examination_subject_id, records } = req.body || {};
    const valid = isId(examination_subject_id) && Array.isArray(records) &&
        records.length > 0 && records.length <= 200 && records.every(validMarks);
    if (!valid) return fail(res, 400, "Please check the marks entered");

    const ids = records.map((r) => r.enrollment_id);
    if (new Set(ids).size !== ids.length) return fail(res, 400, "A student appears more than once");

    const found = await req.db.from("student_enrollments")
        .select("enrollment_id, student_id")
        .eq("tenant_id", req.schoolId).eq("is_deleted", false).in("enrollment_id", ids);
    if (found.error) throw found.error;
    if (found.data.length !== ids.length) return fail(res, 400, "Invalid enrollment_id");

    const studentOf = new Map(found.data.map((e) => [e.enrollment_id, e.student_id]));
    const rows = records.map((r) => ({
        tenant_id: req.schoolId,
        examination_subject_id,
        enrollment_id: r.enrollment_id,
        student_id: studentOf.get(r.enrollment_id),
        marks_obtained: r.marks_obtained ?? null,
        result_status: r.result_status ?? "present",
        remarks: r.remarks || null,
        entered_by: req.user.user_id,
        updated_by: req.user.user_id
    }));

    const { data, error } = await req.db.from("examination_results")
        .upsert(rows, { onConflict: "examination_subject_id,student_id" })
        .select();
    if (error?.code === "42501") return fail(res, 403, "You cannot enter these marks, or results are already published");
    // P0001: rule messages from the database, such as marks above the maximum
    if (error) throw error;
    res.json({ success: true, message: "Marks saved", data });
});

// PUT /results/publish/:examinationId
router.put("/publish/:examinationId", requireAuth, allow("RESULTS.PUBLISH"), async (req, res) => {
    const notFound = () => fail(res, 404, "Unpublished examination not found");
    if (!isId(req.params.examinationId)) return notFound();

    const { data, error } = await req.db.from("examinations")
        .update({
            results_published: true,
            results_published_at: new Date().toISOString(),
            results_published_by: req.user.user_id,
            updated_by: req.user.user_id
        })
        .eq("examination_id", req.params.examinationId).eq("tenant_id", req.schoolId)
        .eq("results_published", false).eq("is_deleted", false)
        .select().maybeSingle();
    if (error) throw error;
    if (!data) return notFound();
    res.json({ success: true, message: "Results published", data });
});

module.exports = router;