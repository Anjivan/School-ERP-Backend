const router = require("express").Router();
const createAdmin = require("../../config/supabase-admin");
const platform = require("../../middlewares/platform.middleware");

const fail = (res, status, message) => res.status(status).json({ success: false, message });
const ok = (res, data, status = 200) => res.status(status).json({ success: true, message: "Success", data });
const text = (v) => (typeof v === "string" && v.trim() ? v.trim() : null);
const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const contact = ["email", "phone", "address", "city", "state", "country"];

router.get("/", platform("SCHOOLS.VIEW"), async (req, res) => {
    const { data, error } = await createAdmin().from("schools").select()
        .eq("is_deleted", false).order("school_name");
    if (error) throw error;
    ok(res, data);
});

router.get("/:id", platform("SCHOOLS.VIEW"), async (req, res) => {
    if (!isId(req.params.id)) return fail(res, 404, "School not found");
    const { data, error } = await createAdmin().from("schools").select()
        .eq("tenant_id", req.params.id).eq("is_deleted", false).maybeSingle();
    if (error) throw error;
    if (!data) return fail(res, 404, "School not found");
    ok(res, data);
});

router.post("/", platform("SCHOOLS.CREATE"), async (req, res) => {
    const body = req.body || {};
    const school = {
        school_code: text(body.school_code)?.toUpperCase(),
        school_name: text(body.school_name)
    };
    if (!school.school_code || !school.school_name) {
        return fail(res, 400, "school_code and school_name are required");
    }
    for (const key of contact) {
        if (text(body[key])) school[key] = text(body[key]);
    }

    const admin = createAdmin();
    const { data, error } = await admin.from("schools").insert(school).select().single();
    if (error?.code === "23505") return fail(res, 409, "This school code already exists");
    if (error) throw error;

    const settings = await admin.from("school_settings").insert({ tenant_id: data.tenant_id });
    if (settings.error) throw settings.error;
    ok(res, data, 201);
});

router.put("/:id", platform("SCHOOLS.UPDATE"), async (req, res) => {
    const changes = {};
    for (const key of ["school_name", ...contact]) {
        if (text(req.body?.[key])) changes[key] = text(req.body[key]);
    }
    if (!isId(req.params.id) || !Object.keys(changes).length) return fail(res, 400, "Nothing to update");

    const { data, error } = await createAdmin().from("schools").update(changes)
        .eq("tenant_id", req.params.id).eq("is_deleted", false).select().maybeSingle();
    if (["23514", "22001"].includes(error?.code)) return fail(res, 400, "Please check the details entered");
    if (error) throw error;
    if (!data) return fail(res, 404, "School not found");
    ok(res, data);
});

router.patch("/:id/status", platform("SCHOOLS.SUSPEND"), async (req, res) => {
    const status = req.body?.status;
    if (!isId(req.params.id) || !["active", "inactive", "suspended"].includes(status)) {
        return fail(res, 400, "Status must be active, inactive or suspended");
    }
    const { data, error } = await createAdmin().from("schools").update({ status })
        .eq("tenant_id", req.params.id).eq("is_deleted", false).select().maybeSingle();
    if (error) throw error;
    if (!data) return fail(res, 404, "School not found");
    ok(res, data);
});

router.post("/:id/admin", platform("SCHOOLS.CREATE"), async (req, res) => {
    const { email, password } = req.body || {};
    const fullName = text(req.body?.full_name);
    if (!isId(req.params.id) || !fullName || !text(email)
        || typeof password !== "string" || password.length < 8) {
        return fail(res, 400, "full_name, email and an 8+ character password are required");
    }

    const admin = createAdmin();
    const { data, error } = await admin.auth.admin.createUser({ email, password, email_confirm: true });
    if (error) return fail(res, 409, error.message);

    const link = await admin.rpc("provision_school_admin", {
        p_tenant_id: req.params.id, p_user_id: data.user.id, p_full_name: fullName
    });
    if (link.error) {
        await admin.auth.admin.deleteUser(data.user.id); // undo the login
        if (link.error.code === "P0001") return fail(res, 400, link.error.message);
        throw link.error;
    }
    ok(res, { user_id: data.user.id }, 201);
});

module.exports = router;