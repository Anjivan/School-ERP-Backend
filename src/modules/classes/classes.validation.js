// classes validation
exports.readClass = (body = {}) => {
    const { class_code, class_name, description = null, display_order = 0, status = "active" } = body;
    if (typeof class_code !== "string" || !class_code.trim()) return null;
    if (typeof class_name !== "string" || !class_name.trim()) return null;
    if (!Number.isInteger(display_order) || display_order < 0) return null;
    if (!["active", "inactive"].includes(status)) return null;
    return {
        class_code: class_code.trim().toUpperCase(),
        class_name: class_name.trim(),
        description, display_order, status
    };
};