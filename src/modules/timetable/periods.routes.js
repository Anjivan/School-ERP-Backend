const crud = require("../../shared/crud");

const isTime = (v) => /^([01]\d|2[0-3]):[0-5]\d$/.test(v);
const types = ["class", "break", "lunch", "assembly", "other"];
const text = (v) => (typeof v === "string" ? v.trim() : "");

const read = (body = {}) => {
    const { start_time, end_time, period_type = "class",
        display_order = 0, status = "active" } = body;
    const period_code = text(body.period_code);
    const period_name = text(body.period_name);

    if (!period_code || period_code.length > 50) return null;
    if (!period_name || period_name.length > 100) return null;
    if (!isTime(start_time) || !isTime(end_time) || end_time <= start_time) return null;
    if (!types.includes(period_type) || !["active", "inactive"].includes(status)) return null;
    if (!Number.isInteger(display_order) || display_order < 0) return null;

    return { period_code, period_name, start_time, end_time, period_type, display_order, status };
};

module.exports = crud({
    table: "timetable_periods",
    id: "period_id",
    read,
    view: "TIMETABLE.VIEW",
    add: "TIMETABLE.MANAGE",
    edit: "TIMETABLE.MANAGE"
});