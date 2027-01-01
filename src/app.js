const express = require("express");
const cors = require("cors");
const v1Routes = require("./routes/v1");

const app = express();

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
    const status = err.status || 500;
    res.status(status).json({
        success: false,
        message: status < 500 ? err.message : "Internal server error"
    });
});

module.exports = app;
