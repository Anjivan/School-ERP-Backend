// Fee plan for one class in one academic year
const crud = require("../../shared/crud");

const text = (v) => (typeof v === "string" ? v.trim() : "");
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));
const statuses = ["draft", "active", "inactive", "archived"];

const read = (body = {}) => {
    const { academic_year_id, class_id, description = null,
        effective_from = null, effective_to = null, structure_status = "draft" } = body;
    const structure_code = text(body.structure_code).toUpperCase();
    const structure_name = text(body.structure_name);

    if (!academic_year_id || !class_id) return null;
    if (!structure_code || structure_code.length > 50) return null;
    if (!structure_name || structure_name.length > 150) return null;
    if (effective_from && !isDate(effective_from)) return null;
    if (effective_to && !isDate(effective_to)) return null;
    if (effective_from && effective_to && effective_to < effective_from) return null;
    if (!statuses.includes(structure_status)) return null;

    return { academic_year_id, class_id, structure_code, structure_name, description,
        effective_from, effective_to, structure_status };
};

module.exports = crud({
    table: "fee_structures",
    id: "fee_structure_id",
    read,
    order: "created_at",
    view: "FEES.VIEW",
    add: "FEES.MANAGE",
    edit: "FEES.MANAGE",
    refs: { academic_year_id: "academic_years", class_id: "classes" }
});