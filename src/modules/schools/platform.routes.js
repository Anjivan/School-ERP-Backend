const router = require("express").Router();
const createSupabase = require("../../config/supabase");
const createAdmin = require("../../config/supabase-admin");

const fail = (res, status, message) => res.status(status).json({ success: false, message });
const ok = (res, data, status = 200) => res.status(status).json({ success: true, message: "Success", data });
const text = (v) => (typeof v === "string" && v.trim() ? v.trim() : null);

// Only your company's platform admins may pass
const platform = (permission) => async (req, res, next) => {
    const [type, token] = (req.headers.authorization || "").split(" ");
    if (type !== "Bearer" || !token) return fail(res, 401, "Login required");

    const db = createSupabase(token);
    const { data: auth, error } = await db.auth.getUser(token);
    if (error) return fail(res, 401, "Invalid or expired token");

    const check = await db.rpc("platform_admin_has_permission", { p_permission_code: permission });
    if (check.error) throw check.error;
    if (check.data !== true) return fail(res, 403, "Access denied");

    req.adminId = auth.user.id;
    next();
};

router.get("/", platform("SCHOOLS.VIEW"), async (req, res) => {
    const { data, error } = await createAdmin().from("schools").select()
        .eq("is_deleted", false).order("school_name");
    if (error) throw error;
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
    for (const key of ["email", "phone", "address", "city", "state"]) school[key] = text(body[key]);

    const admin = createAdmin();
    const { data, error } = await admin.from("schools").insert(school).select().single();
    if (error?.code === "23505") return fail(res, 409, "This school code already exists");
    if (error) throw error;

    const settings = await admin.from("school_settings").insert({ tenant_id: data.tenant_id });
    if (settings.error) throw settings.error;
    ok(res, data, 201);
});

router.patch("/:id/status", platform("SCHOOLS.SUSPEND"), async (req, res) => {
    const status = req.body?.status;
    if (!/^[0-9a-f-]{36}$/i.test(req.params.id) || !["active", "inactive", "suspended"].includes(status)) {
        return fail(res, 400, "Status must be active, inactive or suspended");
    }
    const { data, error } = await createAdmin().from("schools").update({ status })
        .eq("tenant_id", req.params.id).eq("is_deleted", false).select().maybeSingle();
    if (error) throw error;
    if (!data) return fail(res, 404, "School not found");
    ok(res, data);
});

module.exports = router;