const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

const fields = ["timezone", "currency", "date_format", "language", "app_name", "short_name",
    "logo_url", "favicon_url", "primary_color", "secondary_color", "accent_color",
    "pwa_icon_192_url", "pwa_icon_512_url", "meta_description"];

router.get("/", requireAuth, allow("SCHOOL_SETTINGS.VIEW"), async (req, res) => {
    const { data, error } = await req.db.from("school_settings").select()
        .eq("tenant_id", req.schoolId).eq("is_deleted", false).maybeSingle();
    if (error) throw error;
    if (!data) return res.status(404).json({ success: false, message: "Settings not found" });
    res.json({ success: true, message: "Success", data });
});

router.put("/", requireAuth, allow("SCHOOL_SETTINGS.UPDATE"), async (req, res) => {
    // Only the fields listed above can be changed
    const changes = {};
    for (const key of fields) {
        if (req.body?.[key] !== undefined) changes[key] = req.body[key];
    }
    if (!Object.keys(changes).length) {
        return res.status(400).json({ success: false, message: "Nothing to update" });
    }

    const { data, error } = await req.db.from("school_settings")
        .update({ ...changes, updated_by: req.user.user_id })
        .eq("tenant_id", req.schoolId).eq("is_deleted", false)
        .select().maybeSingle();
    if (["23514", "23502", "22001"].includes(error?.code)) {
        return res.status(400).json({ success: false, message: "Please check the details entered" });
    }
    if (error) throw error;
    if (!data) return res.status(404).json({ success: false, message: "Settings not found" });
    res.json({ success: true, message: "Saved", data });
});

module.exports = router;