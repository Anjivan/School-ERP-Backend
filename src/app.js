const express = require("express");
const cors = require("cors");
const supabase = require("./config/supabase");
const v1Routes = require("./routes/v1");

const app = express();

// Middleware
app.use(cors());
app.use(express.json());

// Health check
app.get("/", (req, res) => {
    res.status(200).json({
        success: true,
        message: "ERP Backend API is running successfully"
    });
});

// API routes
app.use("/api/v1", v1Routes);

// Unknown routes
app.use((req, res) => {
    res.status(404).json({ success: false, message: "Route not found" });
});

// Error handler
app.use((err, req, res, next) => {
    console.error(err);
    const status = err.status || 500;
    res.status(status).json({
        success: false,
        message: status < 500 ? err.message : "Internal server error"
    });
});

module.exports = app;