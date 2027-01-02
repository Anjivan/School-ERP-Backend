const crud = require("../../shared/crud");

const read = (body = {}) => {
    const { class_id, subject_id, academic_year_id,
        is_compulsory = true, weekly_periods = null, status = "active" } = body;
    if (!class_id || !subject_id || !academic_year_id) return null;
    if (typeof is_compulsory !== "boolean" || !["active", "inactive"].includes(status)) return null;
    if (weekly_periods !== null && !(Number.isInteger(weekly_periods) && weekly_periods > 0)) return null;
    return { class_id, subject_id, academic_year_id, is_compulsory, weekly_periods, status };
};

module.exports = crud({
    table: "class_subjects",
    id: "class_subject_id",
    read,
    order: "created_at",
    refs: { class_id: "classes", subject_id: "subjects", academic_year_id: "academic_years" }
});