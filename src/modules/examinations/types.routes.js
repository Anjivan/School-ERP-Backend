const crud = require("../../shared/crud");

const text = (v) => (typeof v === "string" ? v.trim() : "");
const categories = ["academic", "practical", "oral", "project", "other"];

const read = (body = {}) => {
    const { description = null, examination_category = "academic",
        display_order = 0, status = "active" } = body;
    const examination_type_code = text(body.examination_type_code);
    const examination_type_name = text(body.examination_type_name);

    if (!examination_type_code || examination_type_code.length > 50) return null;
    if (!examination_type_name || examination_type_name.length > 150) return null;
    if (!categories.includes(examination_category) || !["active", "inactive"].includes(status)) return null;
    if (!Number.isInteger(display_order) || display_order < 0) return null;

    return { examination_type_code, examination_type_name, description,
        examination_category, display_order, status };
};

module.exports = crud({
    table: "examination_types",
    id: "examination_type_id",
    read,
    view: "EXAMS.VIEW",
    add: "EXAMS.MANAGE",
    edit: "EXAMS.MANAGE"
});