// subjects validation
const { readClass } = require("../classes/classes.validation");
const types = ["regular", "language", "elective", "vocational", "co_curricular", "other"];

exports.readSubject = (body = {}) => {
    const { subject_code, subject_name, description, display_order, status, subject_type = "regular" } = body;
    const base = readClass({
        class_code: subject_code, class_name: subject_name, description, display_order, status
    });
    if (!base || !types.includes(subject_type)) return null;
    const { class_code, class_name, ...rest } = base;
    return { ...rest, subject_code: class_code, subject_name: class_name, subject_type };
};