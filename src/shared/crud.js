// List, view, add and edit records that belong to one school
const express = require("express");
const requireAuth = require("../middlewares/auth.middleware");
const allow = require("../middlewares/school.middleware");

const isId = (v) => /^[0-9a-f-]{36}$/i.test(v);
const fail = (res, status, message) => res.status(status).json({ success: false, message });

// Columns that ?search= looks in
const searchable = {
    students: ["first_name", "last_name", "admission_number"],
    staff: ["first_name", "last_name", "employee_number", "phone"],
    guardians: ["first_name", "last_name", "phone"],
    classes: ["class_name", "class_code"],
    sections: ["section_name", "section_code"],
    subjects: ["subject_name", "subject_code"]
};

module.exports = ({ table, id, read, refs = {}, order = "display_order",
    view = "ACADEMICS.VIEW", add = "ACADEMICS.MANAGE", edit = "ACADEMICS.MANAGE" }) => {
    const router = express.Router();
    const records = (req) => req.db.from(table).select("*", { count: "exact" })
        .eq("tenant_id", req.schoolId).eq("is_deleted", false);

    const save = async (req, res) => {
        const row = read(req.body);
        if (!row) return fail(res, 400, "Please check the details entered");
        if (req.params.id && !isId(req.params.id)) return fail(res, 404, "Record not found");

        // Linked records must belong to the same school
        for (const [column, parent] of Object.entries(refs)) {
            const { data, error } = await req.db.from(parent).select(column)
                .eq(column, row[column]).eq("tenant_id", req.schoolId)
                .eq("is_deleted", false).maybeSingle();
            if (error) throw error;
            if (!data) return fail(res, 400, `Invalid ${column}`);
        }

        const query = req.params.id
            ? req.db.from(table).update({ ...row, updated_by: req.user.user_id })
                .eq(id, req.params.id).eq("tenant_id", req.schoolId).eq("is_deleted", false)
            : req.db.from(table)
                .insert({ ...row, tenant_id: req.schoolId, created_by: req.user.user_id });

        const { data, error } = await query.select().maybeSingle();
        if (error?.code === "23505") return fail(res, 409, "This record already exists");
        if (error?.code === "P0001") return fail(res, 400, error.message);
        if (error) throw error;
        if (!data) return fail(res, 404, "Record not found");
        res.status(req.params.id ? 200 : 201).json({ success: true, message: "Saved", data });
    };

    router.get("/", requireAuth, allow(view), async (req, res) => {
        let query = records(req).order(order);

        // Remove symbols that have a special meaning in the database search
        const term = String(req.query.search || "").replace(/[,()%*\\"]/g, "").trim();
        if (term && searchable[table]) {
            query = query.or(searchable[table].map((c) => `${c}.ilike.%${term}%`).join(","));
        }

        // ?page=1 gives 20 records. Without it, the list is returned as before
        const page = parseInt(req.query.page, 10);
        if (page > 0) query = query.range((page - 1) * 20, page * 20 - 1);

        const { data, error, count } = await query;
        if (error) throw error;
        res.json({ success: true, message: "Success", data, total: count });
    });

    router.get("/:id", requireAuth, allow(view), async (req, res) => {
        if (!isId(req.params.id)) return fail(res, 404, "Record not found");
        const { data, error } = await records(req).eq(id, req.params.id).maybeSingle();
        if (error) throw error;
        if (!data) return fail(res, 404, "Record not found");
        res.json({ success: true, message: "Success", data });
    });

    router.post("/", requireAuth, allow(add), save);
    router.put("/:id", requireAuth, allow(edit), save);

    return router;
};