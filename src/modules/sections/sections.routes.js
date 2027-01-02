const crud = require("../../shared/crud");
const { readSection } = require("./sections.validation");

module.exports = crud({
    table: "sections",
    id: "section_id",
    read: readSection,
    refs: { class_id: "classes", academic_year_id: "academic_years" }
});