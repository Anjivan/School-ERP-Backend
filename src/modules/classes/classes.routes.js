const crud = require("../../shared/crud");
const { readClass } = require("./classes.validation");

module.exports = crud({ table: "classes", id: "class_id", read: readClass });