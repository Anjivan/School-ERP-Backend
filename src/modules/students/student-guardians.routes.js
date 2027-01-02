const crud = require("../../shared/crud");

const relations = ["father", "mother", "legal_guardian", "grandfather", "grandmother",
    "brother", "sister", "uncle", "aunt", "other"];

const read = (body = {}) => {
    const { student_id, guardian_id, relationship_type, is_primary = false,
        is_emergency_contact = false, can_pickup_student = false,
        receives_notifications = true, status = "active" } = body;
    const flags = [is_primary, is_emergency_contact, can_pickup_student, receives_notifications];
    if (!student_id || !guardian_id || !relations.includes(relationship_type)) return null;
    if (flags.some((f) => typeof f !== "boolean") || !["active", "inactive"].includes(status)) return null;
    return { student_id, guardian_id, relationship_type, is_primary,
        is_emergency_contact, can_pickup_student, receives_notifications, status };
};

module.exports = crud({
    table: "student_guardians", id: "student_guardian_id", read, order: "created_at",
    view: "GUARDIANS.VIEW", add: "GUARDIANS.MANAGE", edit: "GUARDIANS.MANAGE",
    refs: { student_id: "students", guardian_id: "guardians" }
});