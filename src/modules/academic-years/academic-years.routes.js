const router = require("express").Router();
const controller = require("./academic-years.controller");
const requireAuth = require("../../middlewares/auth.middleware");
const allow = require("../../middlewares/school.middleware");

router.get("/", requireAuth, allow("ACADEMICS.VIEW"), controller.list);
router.post("/", requireAuth, allow("ACADEMICS.MANAGE"), controller.create);
router.put("/:id", requireAuth, allow("ACADEMICS.MANAGE"), controller.update);

module.exports = router;