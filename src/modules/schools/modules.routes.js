const router = require("express").Router();
const createAdmin = require("../../config/supabase-admin");
const platform = require("../../middlewares/platform.middleware");

const fields = ["has_attendance", "has_fees", "has_transport", "has_hostel",
    "has_marketing_module", "show_powered_by"];
const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const fail = (res, message) => res.status(400).json({ success: false, message });

router.get("/:id", platform("SCHOOLS.VIEW"), async (req, res) => {
    if (!isId(req.params.id)) return fail(res, "Invalid school");
    const { data, error } = await createAdmin().from("school_modules").select()
        .eq("tenant_id", req.params.id).maybeSingle();
    if (error) throw error;
    res.json({ success: true, message: "Success", data });
});

router.put("/:id", platform("SCHOOLS.UPDATE"), async (req, res) => {
    const changes = {};
    for (const key of fields) {
        if (typeof req.body?.[key] === "boolean") changes[key] = req.body[key];
    }
    if (!isId(req.params.id) || !Object.keys(changes).length) return fail(res, "Nothing to update");

    const { data, error } = await createAdmin().from("school_modules")
        .upsert({ tenant_id: req.params.id, ...changes, updated_at: new Date().toISOString() })
        .select().single();
    if (error?.code === "23503") return fail(res, "School not found");
    if (error) throw error;
    res.json({ success: true, message: "Saved", data });
});

module.exports = router;