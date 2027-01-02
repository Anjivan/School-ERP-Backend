const createSupabase = require("../config/supabase");

// Only your company's platform admins may pass
module.exports = (permission) => async (req, res, next) => {
    const fail = (status, message) => res.status(status).json({ success: false, message });
    const [type, token] = (req.headers.authorization || "").split(" ");
    if (type !== "Bearer" || !token) return fail(401, "Login required");

    const db = createSupabase(token);
    const { error } = await db.auth.getUser(token);
    if (error) return fail(401, "Invalid or expired token");

    const check = await db.rpc("platform_admin_has_permission", { p_permission_code: permission });
    if (check.error) throw check.error;
    if (check.data !== true) return fail(403, "Access denied");
    next();
};