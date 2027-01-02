const createSupabase = require("../config/supabase");

module.exports = async (req, res, next) => {
    const [type, token] = (req.headers.authorization || "").split(" ");
    if (type !== "Bearer" || !token) {
        return res.status(401).json({ success: false, message: "Login required" });
    }

    const db = createSupabase(token);
    const { data, error } = await db.auth.getUser(token);
    if (error) {
        return res.status(401).json({ success: false, message: "Invalid or expired token" });
    }

    const { data: account, error: dbError } = await db
        .from("user_accounts")
        .select("user_id, full_name, account_status, is_deleted")
        .eq("user_id", data.user.id)
        .maybeSingle();
    if (dbError) throw dbError;

    if (!account || account.is_deleted || account.account_status !== "active") {
        return res.status(403).json({ success: false, message: "This account is not active or registered. Contact your school administrator." });
    }

    req.user = account;
    req.db = db;
    next();
};
