const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");
const createAdmin = require("../../config/supabase-admin");

const fail = (res, status, message) => res.status(status).json({ success: false, message });

router.post("/", requireAuth, allow("USERS.CREATE"), async (req, res) => {
    const { type, record_id, email, mobile, password } = req.body || {};
    let phone = typeof mobile === "string" ? mobile.replace(/[\s-]/g, "") : "";
    if (/^\d{10}$/.test(phone)) phone = `+91${phone}`;

    if (!["teacher", "parent"].includes(type) || !/^[0-9a-f-]{36}$/i.test(record_id || "")
        || (!email && !phone) || typeof password !== "string" || password.length < 8) {
        return fail(res, 400, "type, record_id, email or mobile, and an 8+ character password are required");
    }

    const admin = createAdmin();
    const login = { password };
    if (email) Object.assign(login, { email, email_confirm: true });
    if (phone) Object.assign(login, { phone, phone_confirm: true });

    const { data, error } = await admin.auth.admin.createUser(login);
    if (error) return fail(res, 409, error.message);

    const { error: linkError } = await admin.rpc("provision_school_user", {
        p_tenant_id: req.schoolId,
        p_user_id: data.user.id,
        p_type: type,
        p_record_id: record_id,
        p_created_by: req.user.user_id
    });
    if (linkError) {
        await admin.auth.admin.deleteUser(data.user.id); // undo the login
        if (linkError.code === "P0001") return fail(res, 400, linkError.message);
        throw linkError;
    }
    res.status(201).json({ success: true, message: "Account created", data: { user_id: data.user.id } });
});

module.exports = router;