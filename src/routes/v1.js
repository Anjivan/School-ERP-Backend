const express = require("express");
const router = express.Router();

router.get("/health", (req, res) => {
    res.json({ success: true, message: "API v1 is running" });
});

router.use("/auth", require("../modules/auth/auth.routes"));
router.use("/academic-years", require("../modules/academic-years/academic-years.routes"));
router.use("/classes", require("../modules/classes/classes.routes"));
router.use("/sections", require("../modules/sections/sections.routes"));
router.use("/subjects", require("../modules/subjects/subjects.routes"));
router.use("/class-subjects", require("../modules/subjects/class-subjects.routes"));
router.use("/staff", require("../modules/staff/staff.routes"));
router.use("/teacher-assignments", require("../modules/staff/teacher-assignments.routes"));
module.exports = router;
