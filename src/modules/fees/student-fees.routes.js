// Assign a fee structure to a student and view what they owe
const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));
// Rupees above zero with at most 2 decimal places
const isAmount = (v) => Number.isFinite(v) && v > 0 && v <= 9999999999.99 && Number(v.toFixed(2)) === v;
const fail = (res, status, message) => res.status(status).json({ success: false, message });

// GET /student-fees?enrollment_id=...
router.get("/", requireAuth, allow("FEES.VIEW"), async (req, res) => {
    const { enrollment_id } = req.query;
    if (!isId(enrollment_id)) return fail(res, 400, "enrollment_id is required");

    const { data, error } = await req.db.from("student_fee_assignments")
        .select("*, student_fee_assignment_items(*), fee_installments(*)")
        .eq("tenant_id", req.schoolId).eq("enrollment_id", enrollment_id).eq("is_deleted", false);
    if (error) throw error;
    res.json({ success: true, message: "Success", data });
});

// POST /student-fees  { enrollment_id, fee_structure_id, optional_item_ids, installments: [{ amount, due_date }] }
router.post("/", requireAuth, allow("FEES.MANAGE"), async (req, res) => {
    const { enrollment_id, fee_structure_id, optional_item_ids = [], installments } = req.body || {};

    if (!isId(enrollment_id) || !isId(fee_structure_id)) {
        return fail(res, 400, "enrollment_id and fee_structure_id are required");
    }
    if (!Array.isArray(optional_item_ids) || !optional_item_ids.every(isId)) {
        return fail(res, 400, "Invalid optional_item_ids");
    }
    const valid = Array.isArray(installments) && installments.length > 0 && installments.length <= 12 &&
        installments.every((i) => i && isAmount(i.amount) && isDate(i.due_date));
    if (!valid) return fail(res, 400, "Please check the installments");

    // One database function, so nothing is saved if any part fails
    const { data, error } = await req.db.rpc("assign_student_fee", {
        p_tenant_id: req.schoolId,
        p_enrollment_id: enrollment_id,
        p_fee_structure_id: fee_structure_id,
        p_optional_item_ids: optional_item_ids,
        p_installments: installments
    });
    if (error?.code === "23505") return fail(res, 409, "This fee structure is already assigned to the student");
    if (error?.code === "42501") return fail(res, 403, "You cannot assign fees");
    // P0001: rule messages, such as installments not matching the total
    if (error) throw error;
    res.status(201).json({ success: true, message: "Fee assigned", data: { student_fee_assignment_id: data } });
});

module.exports = router;