// staff validation
const required = ["employee_number", "first_name", "phone", "designation", "joining_date"];
const optional = ["middle_name", "last_name", "date_of_birth", "gender", "alternate_phone",
    "email", "address", "city", "state", "postal_code", "employment_end_date", "notes"];
const types = ["permanent", "temporary", "contract", "part_time", "visiting"];
const statuses = ["active", "inactive", "resigned", "terminated", "retired"];
const genders = [null, "male", "female", "other", "not_specified"];

exports.readStaff = (body = {}) => {
    const row = {};
    for (const key of required) {
        if (typeof body[key] !== "string" || !body[key].trim()) return null;
        row[key] = body[key].trim();
    }
    for (const key of optional) {
        row[key] = typeof body[key] === "string" && body[key].trim() ? body[key].trim() : null;
    }
    row.employment_type = body.employment_type || "permanent";
    row.employment_status = body.employment_status || "active";
    if (!types.includes(row.employment_type) || !statuses.includes(row.employment_status)) return null;
    if (!genders.includes(row.gender)) return null;
    for (const key of ["joining_date", "date_of_birth", "employment_end_date"]) {
        if (row[key] && (!/^\d{4}-\d{2}-\d{2}$/.test(row[key]) || isNaN(Date.parse(row[key])))) return null;
    }
    return row;
};