const router = require("express").Router();
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");
const createAdmin = require("../../config/supabase-admin");

const BUILT_IN = ["SCHOOL_ADMIN", "TEACHER", "PARENT", "STUDENT"];
const isId = (v) => /^[0-9a-f-]{36}$/i.test(v || "");
const fail = (res, status, message) => res.status(status).json({ success: false, message });
const ok = (res, data, status = 200) => res.status(status).json({ success: true, message: "Success", data });
const check = ({ data, error }) => { if (error) throw error; return data; };
const view = [requireAuth, allow("USERS.VIEW")];
const manage = [requireAuth, allow("USERS.UPDATE")];

const findRole = async (req, roleId) => isId(roleId) && check(await createAdmin().from("roles")
    .select("role_id, role_code").eq("role_id", roleId).eq("tenant_id", req.schoolId)
    .eq("is_deleted", false).maybeSingle());

const rolePermissions = async (roleId) => {
    const admin = createAdmin();
    const links = check(await admin.from("role_permissions").select("permission_id")
        .eq("role_id", roleId).eq("is_deleted", false));
    return check(await admin.from("permissions").select("permission_id, permission_code, permission_name")
        .in("permission_id", links.map((l) => l.permission_id)));
};

// True only if the logged-in user has every one of these permissions
const holdsAll = async (req, codes) => {
    for (const code of codes) {
        const held = check(await req.db.rpc("has_school_permission",
            { p_tenant_id: req.schoolId, p_permission_code: code }));
        if (held !== true) return false;
    }
    return true;
};

router.get("/", view, async (req, res) => {
    ok(res, check(await createAdmin().from("roles")
        .select("role_id, role_name, role_code, description")
        .eq("tenant_id", req.schoolId).eq("is_deleted", false).order("role_name")));
});

router.get("/permissions", view, async (req, res) => {
    ok(res, check(await createAdmin().from("permissions")
        .select("permission_id, permission_code, permission_name, module_name")
        .eq("is_deleted", false).order("permission_code")));
});

router.get("/:roleId/permissions", view, async (req, res) => {
    const role = await findRole(req, req.params.roleId);
    if (!role) return fail(res, 404, "Role not found");
    ok(res, await rolePermissions(role.role_id));
});

router.post("/", manage, async (req, res) => {
    const name = String(req.body?.role_name || "").trim();
    const code = name.toUpperCase().replace(/[^A-Z0-9]+/g, "_").replace(/^_|_$/g, "");
    if (!code || name.length > 100) return fail(res, 400, "Enter a role name");
    const { data, error } = await createAdmin().from("roles").insert({
        tenant_id: req.schoolId, role_name: name, role_code: code,
        description: req.body.description || null, created_by: req.user.user_id
    }).select("role_id, role_name, role_code").single();
    if (error?.code === "23505") return fail(res, 409, "This role already exists");
    if (error) throw error;
    ok(res, data, 201);
});

// Send the full list of permission_ids the role should have
router.put("/:roleId/permissions", manage, async (req, res) => {
    const ids = req.body?.permission_ids;
    if (!Array.isArray(ids) || !ids.every(isId)) return fail(res, 400, "permission_ids must be a list");
    const role = await findRole(req, req.params.roleId);
    if (!role) return fail(res, 404, "Role not found");
    if (BUILT_IN.includes(role.role_code)) return fail(res, 403, "Built-in roles cannot be changed");

    const admin = createAdmin();
    const chosen = check(await admin.from("permissions").select("permission_id, permission_code")
        .in("permission_id", ids).eq("is_deleted", false));
    const current = await rolePermissions(role.role_id);
    const codes = [...chosen, ...current].map((p) => p.permission_code);
    if (!(await holdsAll(req, [...new Set(codes)]))) {
        return fail(res, 403, "You can only manage permissions that you have");
    }

    const removed = current.map((p) => p.permission_id).filter((id) => !ids.includes(id));
    if (removed.length) {
        check(await admin.from("role_permissions").update({
            is_deleted: true, deleted_at: new Date().toISOString(), deleted_by: req.user.user_id
        }).eq("role_id", role.role_id).in("permission_id", removed));
    }
    if (chosen.length) {
        check(await admin.from("role_permissions").upsert(chosen.map((p) => ({
            role_id: role.role_id, permission_id: p.permission_id, created_by: req.user.user_id,
            is_deleted: false, deleted_at: null, deleted_by: null
        })), { onConflict: "role_id,permission_id" }));
    }
    ok(res, await rolePermissions(role.role_id));
});

// Give a role to a user, or take it away: { role_id, active }
router.put("/assign/:userId", manage, async (req, res) => {
    const { role_id, active } = req.body || {};
    if (!isId(req.params.userId) || typeof active !== "boolean") return fail(res, 400, "Check the details");
    if (req.params.userId === req.user.user_id) return fail(res, 400, "You cannot change your own roles");

    const role = await findRole(req, role_id);
    const admin = createAdmin();
    const member = check(await admin.from("school_memberships").select("membership_id")
        .eq("tenant_id", req.schoolId).eq("user_id", req.params.userId)
        .eq("is_deleted", false).maybeSingle());
    if (!role || !member) return fail(res, 404, "Role or user not found");

    const codes = (await rolePermissions(role.role_id)).map((p) => p.permission_code);
    if (!(await holdsAll(req, codes))) return fail(res, 403, "You can only manage permissions that you have");

    check(await admin.from("user_role_assignments").upsert({
        tenant_id: req.schoolId, membership_id: member.membership_id, role_id: role.role_id,
        assignment_status: active ? "active" : "inactive", created_by: req.user.user_id,
        is_deleted: false, deleted_at: null, deleted_by: null
    }, { onConflict: "membership_id,role_id" }));
    ok(res, {});
});

module.exports = router;