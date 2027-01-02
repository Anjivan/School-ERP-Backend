// Weekly timetable header for one section
const crud = require("../../shared/crud");
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const isDate = (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(Date.parse(v));

const read = (body = {}) => {
    const { academic_year_id, class_id, section_id, effective_from,
        effective_to = null, description = null, version_number = 1 } = body;
    const timetable_name = typeof body.timetable_name === "string" ? body.timetable_name.trim() : "";

    if (!academic_year_id || !class_id || !section_id) return null;
    if (!timetable_name || timetable_name.length > 150) return null;
    if (!isDate(effective_from)) return null;
    if (effective_to && (!isDate(effective_to) || effective_to < effective_from)) return null;
    if (!Number.isInteger(version_number) || version_number < 1) return null;

    return { academic_year_id, class_id, section_id, timetable_name, description,
        effective_from, effective_to, version_number };
};

const router = crud({
    table: "timetables",
    id: "timetable_id",
    read,
    order: "effective_from",
    view: "TIMETABLE.VIEW",
    add: "TIMETABLE.MANAGE",
    edit: "TIMETABLE.MANAGE",
    refs: { academic_year_id: "academic_years", class_id: "classes", section_id: "sections" }
});

// PUT /timetables/:id/publish
router.put("/:id/publish", requireAuth, allow("TIMETABLE.MANAGE"), async (req, res) => {
    const notFound = () => res.status(404).json({ success: false, message: "Draft timetable not found" });
    if (!isId(req.params.id)) return notFound();

    const { data, error } = await req.db.from("timetables")
        .update({
            timetable_status: "published",
            published_at: new Date().toISOString(),
            published_by: req.user.user_id,
            updated_by: req.user.user_id
        })
        .eq("timetable_id", req.params.id).eq("tenant_id", req.schoolId)
        .eq("timetable_status", "draft").eq("is_deleted", false)
        .select().maybeSingle();
    if (error) throw error;
    if (!data) return notFound();
    res.json({ success: true, message: "Timetable published", data });
});

module.exports = router;