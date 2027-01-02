const crud = require("../../shared/crud");

const optional = ["middle_name", "last_name", "alternate_phone", "email",
    "occupation", "address", "city", "state", "postal_code"];
const text = (v) => (typeof v === "string" && v.trim() ? v.trim() : null);

const read = (body = {}) => {
    const row = {
        first_name: text(body.first_name),
        phone: text(body.phone),
        status: body.status || "active"
    };
    if (!row.first_name || !row.phone || !["active", "inactive"].includes(row.status)) return null;
    for (const key of optional) row[key] = text(body[key]);
    return row;
};

module.exports = crud({
    table: "guardians", id: "guardian_id", read, order: "first_name",
    view: "GUARDIANS.VIEW", add: "GUARDIANS.MANAGE", edit: "GUARDIANS.MANAGE"
});