const router = require("express").Router();
const createAdmin = require("../../config/supabase-admin");
const platform = require("../../middlewares/platform.middleware");

const ADDONS = ["has_transport", "has_hostel", "has_marketing_module", "has_notifications"];
const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));
const isMoney = (v) => typeof v === "number" && v >= 0;
const fail = (res, status, message) => res.status(status).json({ success: false, message });
const check = ({ data, error }) => { if (error) throw error; return data; };

router.get("/:id", platform("SCHOOLS.VIEW"), async (req, res) => {
    if (!isId(req.params.id)) return fail(res, 404, "School not found");
    const admin = createAdmin();
    const history = check(await admin.from("school_subscriptions").select()
        .eq("tenant_id", req.params.id).order("created_at", { ascending: false }));
    const { count, error } = await admin.from("students")
        .select("student_id", { count: "exact", head: true })
        .eq("tenant_id", req.params.id).eq("student_status", "active").eq("is_deleted", false);
    if (error) throw error;

    const current = history[0] || null;
    let amount = null;
    if (current) {
        const base = current.billing_type === "per_student"
            ? count * Number(current.rate_per_student) : Number(current.yearly_fee);
        const addons = current.addons.reduce((sum, a) => sum + a.price, 0);
        amount = { base, addons, yearly_total: base + addons, one_time_setup: Number(current.setup_fee) };
    }
    res.json({ success: true, message: "Success",
        data: { current, active_students: count, amount, history } });
});

router.put("/:id", platform("SCHOOLS.UPDATE"), async (req, res) => {
    const { billing_type, rate_per_student = 0, yearly_fee = 0, setup_fee = 0,
        addons = [], start_date, end_date } = req.body || {};
    const validAddons = Array.isArray(addons)
        && addons.every((a) => ADDONS.includes(a?.code) && isMoney(a.price))
        && new Set(addons.map((a) => a.code)).size === addons.length;

    if (!isId(req.params.id) || !["per_student", "yearly"].includes(billing_type)
        || ![rate_per_student, yearly_fee, setup_fee].every(isMoney) || !validAddons
        || !isDate(start_date) || !isDate(end_date) || end_date <= start_date) {
        return fail(res, 400, "Please check the subscription details");
    }

    const admin = createAdmin();
    const { data, error } = await admin.from("school_subscriptions").insert({
        tenant_id: req.params.id, billing_type, rate_per_student, yearly_fee, setup_fee,
        addons: addons.map(({ code, price }) => ({ code, price })), start_date, end_date
    }).select().single();
    if (error?.code === "23503") return fail(res, 404, "School not found");
    if (error) throw error;

    // Switch on the add-ons that were bought, and switch off the others
    const switches = Object.fromEntries(ADDONS.map((code) => [code, addons.some((a) => a.code === code)]));
    check(await admin.from("school_modules")
        .upsert({ tenant_id: req.params.id, ...switches, updated_at: new Date().toISOString() }));

    res.json({ success: true, message: "Subscription saved", data });
});

module.exports = router;