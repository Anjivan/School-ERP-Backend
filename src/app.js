
const express = require("express");
const cors = require("cors");
const supabase = require("./config/supabase");

const app = express();

// Middleware
app.use(cors());
app.use(express.json());

// Basic health-check route
app.get("/", (req, res) => {
    res.status(200).json({
        success: true,
        message: "ERP Backend API is running successfully"
    });
});

// Export application
module.exports = app;
