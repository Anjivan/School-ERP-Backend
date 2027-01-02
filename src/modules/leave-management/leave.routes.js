const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

const TABLE = "staff_leave_applications";
const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));
const fail = (res, status, message) => res.status(status).json({ success: false, message });
const ok = (res, data, status = 200) => res.status(status).json({ success: true, message: "Success", data });

// Any member of the school (row rules in the database check this)
const member = (req, res, next) => {
    req.schoolId = req.headers["x-school-id"];
    if (!isId(req.schoolId || "")) return fail(res, 400, "x-school-id header is required");
    next();
};

const myStaffId = async (req) => {
    const { data, error } = await req.db.from("staff").select("staff_id")
        .eq("tenant_id", req.schoolId).eq("user_id", req.user.user_id)
        .eq("is_deleted", false).maybeSingle();
    if (error) throw error;
    return data?.staff_id;
};

const list = (req) => req.db.from(TABLE).select()
    .eq("tenant_id", req.schoolId).eq("is_deleted", false)
    .order("start_date", { ascending: false });

router.get("/types", requireAuth, member, async (req, res) => {
    const { data, error } = await req.db.from("staff_leave_types").select()
        .eq("tenant_id", req.schoolId).eq("status", "active").eq("is_deleted", false);
    if (error) throw error;
    ok(res, data);
});

router.post("/apply", requireAuth, member, async (req, res) => {
    const { leave_type_id, start_date, end_date, reason, leave_duration_type = "full_day" } = req.body || {};
    const half = leave_duration_type === "half_day";
    if (!isId(leave_type_id) || !isDate(start_date) || !isDate(end_date) || end_date < start_date
        || typeof reason !== "string" || !reason.trim()
        || !["full_day", "half_day"].includes(leave_duration_type)
        || (half && start_date !== end_date)) {
        return fail(res, 400, "Please check the leave details");
    }
    const staffId = await myStaffId(req);
    if (!staffId) return fail(res, 403, "No staff record for this login");

    const days = half ? 0.5 : (Date.parse(end_date) - Date.parse(start_date)) / 86400000 + 1;
    const { data, error } = await req.db.from(TABLE).insert({
        tenant_id: req.schoolId, staff_id: staffId, leave_type_id, start_date, end_date,
        leave_duration_type, total_leave_days: days, reason: reason.trim(),
        created_by: req.user.user_id
    }).select().single();
    if (error?.code === "P0001") return fail(res, 400, error.message);
    if (error) throw error;
    ok(res, data, 201);
});

router.get("/my", requireAuth, member, async (req, res) => {
    const staffId = await myStaffId(req);
    if (!staffId) return fail(res, 403, "No staff record for this login");
    const { data, error } = await list(req).eq("staff_id", staffId);
    if (error) throw error;
    ok(res, data);
});

router.get("/", requireAuth, allow("STAFF.LEAVE.MANAGE"), async (req, res) => {
    const { data, error } = await list(req);
    if (error) throw error;
    ok(res, data);
});

router.patch("/:id/cancel", requireAuth, member, async (req, res) => {
    if (!isId(req.params.id)) return fail(res, 404, "Application not found");
    const staffId = await myStaffId(req);
    if (!staffId) return fail(res, 403, "No staff record for this login");
    const { data, error } = await req.db.from(TABLE).update({
        application_status: "cancelled", cancelled_at: new Date().toISOString(),
        cancellation_reason: req.body?.reason || null, updated_by: req.user.user_id
    }).eq("leave_application_id", req.params.id).eq("tenant_id", req.schoolId)
        .eq("staff_id", staffId).eq("application_status", "pending").select().maybeSingle();
    if (error) throw error;
    if (!data) return fail(res, 404, "No pending application found");
    ok(res, data);
});

router.patch("/:id/review", requireAuth, allow("STAFF.LEAVE.MANAGE"), async (req, res) => {
    const { status, remarks = null } = req.body || {};
    if (!isId(req.params.id) || !["approved", "rejected"].includes(status)) {
        return fail(res, 400, "Status must be approved or rejected");
    }
    const own = await myStaffId(req);
    let query = req.db.from(TABLE).update({
        application_status: status, reviewer_remarks: remarks,
        reviewed_by: req.user.user_id, reviewed_at: new Date().toISOString(),
        updated_by: req.user.user_id
    }).eq("leave_application_id", req.params.id).eq("tenant_id", req.schoolId)
        .eq("application_status", "pending");
    if (own) query = query.neq("staff_id", own); // nobody approves their own leave
    const { data, error } = await query.select().maybeSingle();
    if (error) throw error;
    if (!data) return fail(res, 404, "No pending application you can review");
    ok(res, data);
});

module.exports = router;