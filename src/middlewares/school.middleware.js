const createAdmin = require("../config/supabase-admin");

// API path and the switch that controls it
const switches = {
    attendance: "has_attendance",
    "fee-categories": "has_fees",
    "fee-structures": "has_fees",
    "fee-structure-items": "has_fees",
    "student-fees": "has_fees",
    payments: "has_fees",
    transport: "has_transport",
    hostel: "has_hostel",
    notifications: "has_notifications"
};
const defaults = { has_attendance: true, has_fees: true };

// Checks the user's permission, and that the school has this module
module.exports = (permission) => async (req, res, next) => {
    const deny = (status, message) => res.status(status).json({ success: false, message });
    const schoolId = req.headers["x-school-id"] || "";
    if (!/^[0-9a-f-]{36}$/i.test(schoolId)) return deny(400, "x-school-id header is required");

    const { data, error } = await req.db.rpc("has_school_permission", {
        p_tenant_id: schoolId,
        p_permission_code: permission
    });
    if (error) throw error;
    if (data !== true) return deny(403, "Access denied");

    const flag = switches[req.baseUrl.split("/")[3]];
    if (flag) {
        const modules = await createAdmin().from("school_modules").select(flag)
            .eq("tenant_id", schoolId).maybeSingle();
        if (modules.error) throw modules.error;
        if (!(modules.data ?? defaults)[flag]) return deny(403, "This module is not enabled for your school");
    }

    req.schoolId = schoolId;
    next();
};