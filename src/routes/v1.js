const express = require("express");

const router = express.Router();

router.get("/health", (req, res) => {
    res.json({ success: true, message: "API v1 is running" });
});

// Add each module here once its routes file has code:
// router.use("/auth", require("../modules/auth/auth.routes"));

module.exports = router;