// Amount for each fee category inside a fee plan
const crud = require("../../shared/crud");

const read = (body = {}) => {
    const { fee_structure_id, fee_category_id, fee_amount, is_optional = false,
        display_order = 0, status = "active" } = body;
    const description = typeof body.description === "string" ? body.description.trim() || null : null;

    if (!fee_structure_id || !fee_category_id) return null;
    // Rupees with at most 2 decimal places
    if (!Number.isFinite(fee_amount) || fee_amount < 0 || fee_amount > 9999999999.99) return null;
    if (Number(fee_amount.toFixed(2)) !== fee_amount) return null;
    if (typeof is_optional !== "boolean" || !["active", "inactive"].includes(status)) return null;
    if (!Number.isInteger(display_order) || display_order < 0) return null;

    return { fee_structure_id, fee_category_id, fee_amount, is_optional,
        description, display_order, status };
};

module.exports = crud({
    table: "fee_structure_items",
    id: "fee_structure_item_id",
    read,
    view: "FEES.VIEW",
    add: "FEES.MANAGE",
    edit: "FEES.MANAGE",
    refs: { fee_structure_id: "fee_structures", fee_category_id: "fee_categories" }
});