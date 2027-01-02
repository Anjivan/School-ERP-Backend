const crud = require("../../shared/crud");

const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));

const read = (body = {}) => {
    const { teacher_staff_id, academic_year_id, class_id, section_id, subject_id,
        start_date, end_date = null, is_class_teacher = false,
        assignment_status = "active", remarks = null } = body;
    if (!teacher_staff_id || !academic_year_id || !class_id || !section_id || !subject_id) return null;
    if (!isDate(start_date) || (end_date && (!isDate(end_date) || end_date < start_date))) return null;
    if (typeof is_class_teacher !== "boolean") return null;
    if (!["active", "inactive", "completed"].includes(assignment_status)) return null;
    return { teacher_staff_id, academic_year_id, class_id, section_id, subject_id,
        start_date, end_date, is_class_teacher, assignment_status, remarks };
};

module.exports = crud({
    table: "teacher_class_subject_assignments",
    id: "teacher_assignment_id",
    read,
    order: "start_date",
    view: "ASSIGNMENTS.VIEW",
    add: "ASSIGNMENTS.MANAGE",
    edit: "ASSIGNMENTS.MANAGE"
});