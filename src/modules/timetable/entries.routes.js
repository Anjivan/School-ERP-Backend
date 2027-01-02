// One slot in the week: day + period + teacher assignment.
// The database blocks teacher and room double booking.
const crud = require("../../shared/crud");
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const days = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"];

const read = (body = {}) => {
    const { timetable_id, period_id, teacher_assignment_id, day_of_week,
        room_number = null, status = "active", remarks = null } = body;

    if (!timetable_id || !period_id || !teacher_assignment_id) return null;
    if (!days.includes(day_of_week) || !["active", "inactive"].includes(status)) return null;
    if (room_number !== null && (typeof room_number !== "string" || room_number.length > 50)) return null;

    return { timetable_id, period_id, teacher_assignment_id, day_of_week,
        room_number, status, remarks };
};

const router = crud({
    table: "timetable_entries",
    id: "timetable_entry_id",
    read,
    order: "created_at",
    view: "TIMETABLE.VIEW",
    add: "TIMETABLE.MANAGE",
    edit: "TIMETABLE.MANAGE",
    refs: {
        timetable_id: "timetables",
        period_id: "timetable_periods",
        teacher_assignment_id: "teacher_class_subject_assignments"
    }
});

// GET /timetable-entries/week/:timetableId
router.get("/week/:timetableId", requireAuth, allow("TIMETABLE.VIEW"), async (req, res) => {
    if (!isId(req.params.timetableId)) {
        return res.status(400).json({ success: false, message: "Invalid timetable_id" });
    }
    const { data, error } = await req.db.from("timetable_entries").select()
        .eq("tenant_id", req.schoolId).eq("timetable_id", req.params.timetableId)
        .eq("status", "active").eq("is_deleted", false);
    if (error) throw error;
    res.json({ success: true, message: "Success", data });
});

module.exports = router;