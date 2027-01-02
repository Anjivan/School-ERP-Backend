// sections validation
const { readClass } = require("../classes/classes.validation");

exports.readSection = (body = {}) => {
    const { class_id, academic_year_id, section_code, section_name,
        student_capacity = null, display_order, status } = body;
    const base = readClass({ class_code: section_code, class_name: section_name, display_order, status });
    if (!base || !class_id || !academic_year_id) return null;
    if (student_capacity !== null && !(Number.isInteger(student_capacity) && student_capacity > 0)) return null;
    return {
        class_id, academic_year_id, student_capacity,
        section_code: base.class_code, section_name: base.class_name,
        display_order: base.display_order, status: base.status
    };
};