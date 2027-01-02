// academic-years validation
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));

exports.readYear = (body = {}) => {
    const { academic_year_name, start_date, end_date, status = "upcoming" } = body;
    if (typeof academic_year_name !== "string" || !academic_year_name.trim()) return null;
    if (!isDate(start_date) || !isDate(end_date) || end_date <= start_date) return null;
    if (!["upcoming", "active", "completed"].includes(status)) return null;
    return { academic_year_name: academic_year_name.trim(), start_date, end_date, status };
};