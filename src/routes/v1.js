const express = require("express");
const router = express.Router();

router.get("/health", (req, res) => {
    res.json({ success: true, message: "API v1 is running" });
});

const routes = {
    "/auth": "auth/auth.routes",
    "/my": "users/my.routes",
    "/platform/schools": "schools/platform.routes",
    "/platform/school-modules": "schools/modules.routes",
    "/platform/subscriptions": "subscriptions/subscriptions.routes",
    "/users": "users/users.routes",
    "/roles": "roles-permissions/roles.routes",
    "/academic-years": "academic-years/academic-years.routes",
    "/classes": "classes/classes.routes",
    "/sections": "sections/sections.routes",
    "/subjects": "subjects/subjects.routes",
    "/class-subjects": "subjects/class-subjects.routes",
    "/staff": "staff/staff.routes",
    "/teacher-assignments": "staff/teacher-assignments.routes",
    "/students": "students/students.routes",
    "/guardians": "parents/parents.routes",
    "/student-guardians": "students/student-guardians.routes",
    "/enrollments": "admissions/enrollments.routes",
    "/school/settings": "schools/settings.routes",
    "/leave": "leave-management/leave.routes",
    "/leave-types": "leave-management/leave-types.routes",
    "/leave-balances": "leave-management/leave-balances.routes",
    "/attendance": "attendance/attendance.routes",
    "/timetable-periods": "timetable/periods.routes",
    "/timetables": "timetable/timetables.routes",
    "/timetable-entries": "timetable/entries.routes",
    "/homework": "homework/homework.routes",
    "/examination-types": "examinations/types.routes",
    "/examinations": "examinations/examinations.routes",
    "/examination-class-sections": "examinations/class-sections.routes",
    "/examination-subjects": "examinations/subjects.routes",
    "/results": "grades-results/grades-results.routes",
    "/fee-categories": "fees/categories.routes",
    "/fee-structures": "fees/structures.routes",
    "/fee-structure-items": "fees/structure-items.routes",
    "/student-fees": "fees/student-fees.routes"
};

for (const [path, file] of Object.entries(routes)) {
    router.use(path, require(`../modules/${file}`));
}

module.exports = router;