const crud = require("../../shared/crud");

const statuses = ["active", "promoted", "transferred", "withdrawn", "completed"];
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));

const read = (body = {}) => {
    const { student_id, academic_year_id, class_id, section_id,
        enrollment_date, enrollment_status = "active", remarks = null } = body;
    if (!student_id || !academic_year_id || !class_id || !section_id) return null;
    if (!statuses.includes(enrollment_status)) return null;
    const row = { student_id, academic_year_id, class_id, section_id, enrollment_status, remarks };
    if (enrollment_date) {
        if (!isDate(enrollment_date)) return null;
        row.enrollment_date = enrollment_date;
    }
    return row;
};

module.exports = crud({
    table: "student_enrollments", id: "enrollment_id", read, order: "enrollment_date",
    view: "STUDENTS.VIEW", add: "STUDENTS.CREATE", edit: "STUDENTS.UPDATE"
});