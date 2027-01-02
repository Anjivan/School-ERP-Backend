// Subject papers: date, time and marks for one class section
const crud = require("../../shared/crud");

const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));
const isTime = (v) => /^([01]\d|2[0-3]):[0-5]\d$/.test(v);
const kinds = ["theory", "practical", "oral", "project", "other"];
const statuses = ["scheduled", "completed", "cancelled"];

const read = (body = {}) => {
    const { examination_class_section_id, subject_id, assessment_type = "theory",
        maximum_marks, passing_marks, examination_date, start_time = null,
        end_time = null, examination_status = "scheduled", remarks = null } = body;

    if (!examination_class_section_id || !subject_id) return null;
    if (!kinds.includes(assessment_type) || !statuses.includes(examination_status)) return null;
    if (!Number.isFinite(maximum_marks) || maximum_marks <= 0 || maximum_marks > 99999) return null;
    if (!Number.isFinite(passing_marks) || passing_marks < 0 || passing_marks > maximum_marks) return null;
    if (!isDate(examination_date)) return null;
    // Give both times or neither
    if ((start_time || end_time) &&
        (!isTime(start_time) || !isTime(end_time) || end_time <= start_time)) return null;

    return { examination_class_section_id, subject_id, assessment_type, maximum_marks,
        passing_marks, examination_date, start_time, end_time, examination_status, remarks };
};

module.exports = crud({
    table: "examination_subjects",
    id: "examination_subject_id",
    read,
    order: "examination_date",
    view: "EXAMS.VIEW",
    add: "EXAMS.MANAGE",
    edit: "EXAMS.MANAGE",
    refs: { examination_class_section_id: "examination_class_sections", subject_id: "subjects" }
});