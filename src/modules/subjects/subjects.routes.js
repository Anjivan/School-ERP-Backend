const crud = require("../../shared/crud");
const { readSubject } = require("./subjects.validation");

module.exports = crud({ table: "subjects", id: "subject_id", read: readSubject });