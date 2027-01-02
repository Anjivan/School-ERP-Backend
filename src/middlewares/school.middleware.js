// Checks that the logged-in user has this permission in the chosen school
module.exports = (permission) => async (req, res, next) => {
    const schoolId = req.headers["x-school-id"] || "";
    if (!/^[0-9a-f-]{36}$/i.test(schoolId)) {
        return res.status(400).json({ success: false, message: "x-school-id header is required" });
    }
    const { data, error } = await req.db.rpc("has_school_permission", {
        p_tenant_id: schoolId,
        p_permission_code: permission
    });
    if (error) throw error;
    if (data !== true) {
        return res.status(403).json({ success: false, message: "Access denied" });
    }
    req.schoolId = schoolId;
    next();
};