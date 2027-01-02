// Which class sections sit an examination
const crud = require("../../shared/crud");

const read = (body = {}) => {
    const { examination_id, class_id, section_id,
        participation_status = "active", remarks = null } = body;

    if (!examination_id || !class_id || !section_id) return null;
    if (!["active", "inactive"].includes(participation_status)) return null;

    return { examination_id, class_id, section_id, participation_status, remarks };
};

module.exports = crud({
    table: "examination_class_sections",
    id: "examination_class_section_id",
    read,
    order: "created_at",
    view: "EXAMS.VIEW",
    add: "EXAMS.MANAGE",
    edit: "EXAMS.MANAGE",
    refs: { examination_id: "examinations", class_id: "classes", section_id: "sections" }
});