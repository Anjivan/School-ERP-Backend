const express = require("express");
const router = express.Router();

router.get("/health", (req, res) => {
    res.json({ success: true, message: "API v1 is running" });
});

router.use("/auth", require("../modules/auth/auth.routes"));
router.use("/platform/schools", require("../modules/schools/platform.routes"));
router.use("/users", require("../modules/users/users.routes"));
router.use("/academic-years", require("../modules/academic-years/academic-years.routes"));
router.use("/classes", require("../modules/classes/classes.routes"));
router.use("/sections", require("../modules/sections/sections.routes"));
router.use("/subjects", require("../modules/subjects/subjects.routes"));
router.use("/class-subjects", require("../modules/subjects/class-subjects.routes"));
router.use("/staff", require("../modules/staff/staff.routes"));
router.use("/teacher-assignments", require("../modules/staff/teacher-assignments.routes"));
router.use("/students", require("../modules/students/students.routes"));
router.use("/guardians", require("../modules/parents/parents.routes"));
router.use("/student-guardians", require("../modules/students/student-guardians.routes"));
router.use("/enrollments", require("../modules/admissions/enrollments.routes"));
router.use("/school/settings", require("../modules/schools/settings.routes"));
router.use("/leave", require("../modules/leave-management/leave.routes"));
router.use("/leave-types", require("../modules/leave-management/leave-types.routes"));

module.exports = router;