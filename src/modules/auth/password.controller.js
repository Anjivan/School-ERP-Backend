const createSupabase = require("../../config/supabase");
const createAdmin = require("../../config/supabase-admin");

const fail = (res, status, message) => res.status(status).json({ success: false, message });
const done = (res, message) => res.json({ success: true, message, data: {} });
const isStrong = (v) => typeof v === "string" && v.length >= 8;

exports.change = async (req, res) => {
    const { current_password, new_password } = req.body || {};
    if (!current_password || !isStrong(new_password)) {
        return fail(res, 400, "Current password and a new password of 8+ characters are required");
    }

    const admin = createAdmin();
    const { data, error } = await admin.auth.admin.getUserById(req.user.user_id);
    if (error) throw error;

    // Confirm the current password before changing it
    const login = data.user.email
        ? { email: data.user.email, password: current_password }
        : { phone: data.user.phone, password: current_password };
    const check = await createSupabase().auth.signInWithPassword(login);
    if (check.error) return fail(res, 401, "Current password is wrong");

    const update = await admin.auth.admin.updateUserById(req.user.user_id, { password: new_password });
    if (update.error) return fail(res, 400, update.error.message);
    done(res, "Password changed");
};

exports.reset = async (req, res) => {
    const { new_password } = req.body || {};
    if (!/^[0-9a-f-]{36}$/i.test(req.params.userId) || !isStrong(new_password)) {
        return fail(res, 400, "A new password of 8+ characters is required");
    }

    const admin = createAdmin();
    const { data, error } = await admin.from("school_memberships").select("tenant_id")
        .eq("user_id", req.params.userId).eq("is_deleted", false);
    if (error) throw error;
    if (!data.some((m) => m.tenant_id === req.schoolId)) return fail(res, 404, "User not found");
    // A school must not control a login that another school also uses
    if (data.length > 1) return fail(res, 403, "This user belongs to more than one school");

    const update = await admin.auth.admin.updateUserById(req.params.userId, { password: new_password });
    if (update.error) return fail(res, 400, update.error.message);
    done(res, "Password reset");
};