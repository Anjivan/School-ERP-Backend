const createSupabase = require("../../config/supabase");
const createAdmin = require("../../config/supabase-admin");

const text = (v) => (typeof v === "string" ? v.trim() : "");

module.exports = async (req, res) => {
    const fail = () => res.status(401).json({ success: false, message: "Invalid login details" });
    const schoolCode = text(req.body?.school_code).toUpperCase();
    const admissionNumber = text(req.body?.admission_number);
    const password = req.body?.password;
    if (!schoolCode || !admissionNumber || typeof password !== "string") return fail();

    const admin = createAdmin();
    const school = await admin.from("schools").select("tenant_id")
        .eq("school_code", schoolCode).eq("status", "active").eq("is_deleted", false).maybeSingle();
    if (school.error) throw school.error;
    if (!school.data) return fail();

    const student = await admin.from("students").select("user_id")
        .eq("tenant_id", school.data.tenant_id).eq("admission_number", admissionNumber)
        .eq("is_deleted", false).maybeSingle();
    if (student.error) throw student.error;
    if (!student.data?.user_id) return fail();

    const user = await admin.auth.admin.getUserById(student.data.user_id);
    if (user.error) throw user.error;

    const { data, error } = await createSupabase().auth
        .signInWithPassword({ email: user.data.user.email, password });
    if (error) return fail();

    const { access_token, refresh_token } = data.session;
    res.json({ success: true, message: "Login successful", data: { access_token, refresh_token } });
};