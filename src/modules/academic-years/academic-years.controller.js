// academic-years controller
const service = require("./academic-years.service");
const { readYear } = require("./academic-years.validation");

const send = (res, { data, error }, status = 200) => {
    if (error?.code === "23505") {
        return res.status(409).json({ success: false, message: "This year name or an active year already exists" });
    }
    if (error) throw error;
    if (!data) return res.status(404).json({ success: false, message: "Academic year not found" });
    res.status(status).json({ success: true, message: "Success", data });
};

const invalid = (res) =>
    res.status(400).json({ success: false, message: "Check the name, dates and status" });

exports.list = async (req, res) =>
    send(res, await service.list(req.db, req.schoolId));

exports.create = async (req, res) => {
    const year = readYear(req.body);
    if (!year) return invalid(res);
    send(res, await service.create(req.db, req.schoolId, req.user.user_id, year), 201);
};

exports.update = async (req, res) => {
    const year = readYear(req.body);
    if (!year) return invalid(res);
    send(res, await service.update(req.db, req.schoolId, req.user.user_id, req.params.id, year));
};