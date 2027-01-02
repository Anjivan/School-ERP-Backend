const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");
const createAdmin = require("../../config/supabase-admin");

const fail = (res, status, message) => res.status(status).json({ success: false, message });
const isId = (v) => /^[0-9a-f-]{36}$/i.test(v || "");

router.get("/", requireAuth, allow("USERS.VIEW"), async (req, res) => {
    const page = Math.max(parseInt(req.query.page, 10) || 1, 1);
    const from = (page - 1) * 20;
    const admin = createAdmin();

    const members = await admin.from("school_memberships")
        .select("user_id, membership_status", { count: "exact" })
        .eq("tenant_id", req.schoolId).eq("is_deleted", false)
        .order("user_id").range(from, from + 19);
    if (members.error) throw members.error;

    const accounts = await admin.from("user_accounts").select("user_id, full_name, phone")
        .in("user_id", members.data.map((m) => m.user_id));
    if (accounts.error) throw accounts.error;

    const users = members.data.map((m) => ({
        ...accounts.data.find((a) => a.user_id === m.user_id),
        status: m.membership_status
    }));
    res.json({ success: true, message: "Success", data: { users, page, total: members.count } });
});

router.post("/", requireAuth, allow("USERS.CREATE"), async (req, res) => {
    const { type, record_id, email, mobile, password } = req.body || {};
    const isStudent = type === "student";
    let phone = typeof mobile === "string" ? mobile.replace(/[\s-]/g, "") : "";
    if (/^\d{10}$/.test(phone)) phone = `+91${phone}`;

    if (!["teacher", "parent", "student"].includes(type) || !isId(record_id)
        || (!isStudent && !email && !phone)
        || typeof password !== "string" || password.length < 8) {
        return fail(res, 400, "Check type, record_id, email or mobile, and an 8+ character password");
    }

    const login = { password };
    if (isStudent) {
        // Students sign in by admission number; this internal address is never emailed
        Object.assign(login, { email: `${record_id}@students.anjivan.invalid`, email_confirm: true });
    } else {
        if (email) Object.assign(login, { email, email_confirm: true });
        if (phone) Object.assign(login, { phone, phone_confirm: true });
    }

    const admin = createAdmin();
    const { data, error } = await admin.auth.admin.createUser(login);
    if (error) return fail(res, 409, error.message);

    const { error: linkError } = await admin.rpc("provision_school_user", {
        p_tenant_id: req.schoolId, p_user_id: data.user.id, p_type: type,
        p_record_id: record_id, p_created_by: req.user.user_id
    });
    if (linkError) {
        await admin.auth.admin.deleteUser(data.user.id); // undo the login
        if (linkError.code === "P0001") return fail(res, 400, linkError.message);
        throw linkError;
    }
    res.status(201).json({ success: true, message: "Account created", data: { user_id: data.user.id } });
});

router.patch("/:userId/status", requireAuth, allow("USERS.UPDATE"), async (req, res) => {
    const status = req.body?.status;
    if (!isId(req.params.userId) || !["active", "inactive", "suspended"].includes(status)) {
        return fail(res, 400, "Status must be active, inactive or suspended");
    }
    if (req.params.userId === req.user.user_id) return fail(res, 400, "You cannot change your own status");

    const { data, error } = await createAdmin().from("school_memberships")
        .update({ membership_status: status })
        .eq("tenant_id", req.schoolId).eq("user_id", req.params.userId)
        .eq("is_deleted", false).select("user_id, membership_status").maybeSingle();
    if (error) throw error;
    if (!data) return fail(res, 404, "User not found");
    res.json({ success: true, message: "Saved", data });
});

module.exports = router;