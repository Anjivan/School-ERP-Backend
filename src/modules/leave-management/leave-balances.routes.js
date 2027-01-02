const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");
const createAdmin = require("../../config/supabase-admin");

const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const fail = (res, status, message) => res.status(status).json({ success: false, message });
const ok = (res, data) => res.json({ success: true, message: "Success", data });

// Staff see their own balance (database row rules limit the result)
router.get("/my", requireAuth, async (req, res) => {
    const schoolId = req.headers["x-school-id"] || "";
    if (!isId(schoolId)) return fail(res, 400, "x-school-id header is required");
    const { data, error } = await req.db.from("staff_leave_balances").select()
        .eq("tenant_id", schoolId).eq("is_deleted", false);
    if (error) throw error;
    ok(res, data);
});

router.get("/", requireAuth, allow("STAFF.LEAVE.MANAGE"), async (req, res) => {
    const { data, error } = await createAdmin().from("staff_leave_balances").select()
        .eq("tenant_id", req.schoolId).eq("is_deleted", false);
    if (error) throw error;
    ok(res, data);
});

// Admin sets the yearly leave for one staff member
router.put("/", requireAuth, allow("STAFF.LEAVE.MANAGE"), async (req, res) => {
    const { staff_id, leave_type_id, academic_year_id, annual_entitlement } = req.body || {};
    if (![staff_id, leave_type_id, academic_year_id].every(isId)
        || typeof annual_entitlement !== "number" || annual_entitlement < 0) {
        return fail(res, 400, "Please check the details entered");
    }

    const admin = createAdmin();
    const links = { staff: { staff_id }, staff_leave_types: { leave_type_id },
        academic_years: { academic_year_id } };
    for (const [table, match] of Object.entries(links)) {
        const { data, error } = await admin.from(table).select("tenant_id")
            .match({ ...match, tenant_id: req.schoolId, is_deleted: false }).maybeSingle();
        if (error) throw error;
        if (!data) return fail(res, 400, `Invalid ${Object.keys(match)[0]}`);
    }

    const { data, error } = await admin.from("staff_leave_balances").upsert(
        { tenant_id: req.schoolId, staff_id, leave_type_id, academic_year_id, annual_entitlement },
        { onConflict: "tenant_id,staff_id,leave_type_id,academic_year_id" }
    ).select().single();
    if (error?.code === "23514") return fail(res, 400, "Leave is less than the days already used");
    if (error) throw error;
    ok(res, data);
});

module.exports = router;