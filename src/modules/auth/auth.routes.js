const router = require("express").Router();
const controller = require("./auth.controller");
const requireAuth = require("../../middlewares/auth.middleware");

router.post("/login", controller.login);
router.post("/refresh", controller.refresh);
router.post("/logout", requireAuth, controller.logout);
router.get("/me", requireAuth, controller.me);

module.exports = router;