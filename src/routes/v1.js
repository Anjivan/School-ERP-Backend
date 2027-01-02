const express = require("express");
const router = express.Router();

router.get("/health", (req, res) => {
    res.json({ success: true, message: "API v1 is running" });
});

router.use("/auth", require("../modules/auth/auth.routes"));
router.use("/academic-years", require("../modules/academic-years/academic-years.routes"));

module.exports = router;
