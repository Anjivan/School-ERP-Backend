const crud = require("../../shared/crud");
const { readStaff } = require("./staff.validation");

module.exports = crud({
    table: "staff",
    id: "staff_id",
    read: readStaff,
    order: "first_name",
    view: "STAFF.VIEW",
    add: "STAFF.CREATE",
    edit: "STAFF.UPDATE"
});