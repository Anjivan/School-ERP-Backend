const crud = require("../../shared/crud");

const text = (v) => (typeof v === "string" && v.trim() ? v.trim() : null);

const read = (body = {}) => {
    const { description = null, is_paid = true, requires_document = false,
        annual_quota = null, display_order = 0, status = "active" } = body;
    const leave_code = text(body.leave_code)?.toUpperCase();
    const leave_name = text(body.leave_name);
    if (!leave_code || !leave_name || !["active", "inactive"].includes(status)) return null;
    if (typeof is_paid !== "boolean" || typeof requires_document !== "boolean") return null;
    if (annual_quota !== null && !(typeof annual_quota === "number" && annual_quota >= 0)) return null;
    if (!Number.isInteger(display_order) || display_order < 0) return null;
    return { leave_code, leave_name, description, is_paid, requires_document,
        annual_quota, display_order, status };
};

module.exports = crud({
    table: "staff_leave_types", id: "leave_type_id", read,
    view: "STAFF.LEAVE.MANAGE", add: "STAFF.LEAVE.MANAGE", edit: "STAFF.LEAVE.MANAGE"
});