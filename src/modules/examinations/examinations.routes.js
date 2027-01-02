const crud = require("../../shared/crud");

const text = (v) => (typeof v === "string" ? v.trim() : "");
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));
const statuses = ["draft", "scheduled", "ongoing", "completed", "cancelled"];

const read = (body = {}) => {
    const { academic_year_id, examination_type_id, start_date, end_date,
        description = null, examination_status = "draft", remarks = null } = body;
    const examination_code = text(body.examination_code);
    const examination_name = text(body.examination_name);

    if (!academic_year_id || !examination_type_id) return null;
    if (!examination_code || examination_code.length > 50) return null;
    if (!examination_name || examination_name.length > 150) return null;
    if (!isDate(start_date) || !isDate(end_date) || end_date < start_date) return null;
    if (!statuses.includes(examination_status)) return null;

    return { academic_year_id, examination_type_id, examination_code, examination_name,
        description, start_date, end_date, examination_status, remarks };
};

module.exports = crud({
    table: "examinations",
    id: "examination_id",
    read,
    order: "start_date",
    view: "EXAMS.VIEW",
    add: "EXAMS.MANAGE",
    edit: "EXAMS.MANAGE",
    refs: { academic_year_id: "academic_years", examination_type_id: "examination_types" }
});