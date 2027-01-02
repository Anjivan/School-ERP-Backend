const router = require("express").Router();
const controller = require("./auth.controller");
const password = require("./password.controller");
const studentLogin = require("./student-login.controller");
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");
const limit = require("../../middlewares/login-limit.middleware");

router.post("/login", limit, controller.login);
router.post("/student-login", limit, studentLogin);
router.post("/refresh", controller.refresh);
router.post("/logout", requireAuth, controller.logout);
router.get("/me", requireAuth, controller.me);
router.post("/change-password", requireAuth, password.change);
router.post("/reset-password/:userId", requireAuth, allow("USERS.UPDATE"), password.reset);

module.exports = router;