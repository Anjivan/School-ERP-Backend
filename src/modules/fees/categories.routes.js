const crud = require("../../shared/crud");

const text = (v) => (typeof v === "string" ? v.trim() : "");
const types = ["admission", "tuition", "examination", "transport", "hostel", "library", "other"];

const read = (body = {}) => {
    const { description = null, category_type = "other", is_recurring = false,
        display_order = 0, status = "active" } = body;
    const category_code = text(body.category_code).toUpperCase();
    const category_name = text(body.category_name);

    if (!category_code || category_code.length > 50) return null;
    if (!category_name || category_name.length > 150) return null;
    if (!types.includes(category_type) || typeof is_recurring !== "boolean") return null;
    if (!Number.isInteger(display_order) || display_order < 0) return null;
    if (!["active", "inactive"].includes(status)) return null;

    return { category_code, category_name, description, category_type,
        is_recurring, display_order, status };
};

module.exports = crud({
    table: "fee_categories",
    id: "fee_category_id",
    read,
    view: "FEES.VIEW",
    add: "FEES.MANAGE",
    edit: "FEES.MANAGE"
});