const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");
const createAdmin = require("../../config/supabase-admin");

// List this school's roles
router.get("/", requireAuth, allow("USERS.VIEW"), async (req, res) => {
    const { data, error } = await createAdmin().from("roles")
        .select("role_id, role_name, role_code, description")
        .eq("tenant_id", req.schoolId).eq("is_deleted", false).order("role_name");
    if (error) throw error;
    res.json({ success: true, message: "Success", data });
});

module.exports = router;