const express = require("express");
const cors = require("cors");
const v1Routes = require("./routes/v1");

const app = express();

// Render sits in front of the app; this gives the visitor's real address
app.set("trust proxy", 1);

app.use(cors());
app.use(express.json());

app.get("/", (req, res) => {
    res.json({ success: true, message: "ERP Backend API is running successfully" });
});

app.use("/api/v1", v1Routes);

app.use((req, res) => {
    res.status(404).json({ success: false, message: "Route not found" });
});

app.use((err, req, res, next) => {
    console.error(err);
    // P0001 is a rule message raised by our own database functions
    const status = err.code === "P0001" ? 400 : err.status || 500;
    res.status(status).json({
        success: false,
        message: status < 500 ? err.message : "Internal server error"
    });
});

module.exports = app;