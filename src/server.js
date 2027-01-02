
require("dotenv").config();

const app = require("./app");

const PORT = process.env.PORT || 5000;

app.listen(PORT, (error) => {
    if (error) {
        console.error("Server could not start:", error.message);
        process.exit(1);
    }
    console.log(`ERP Backend server is running on port ${PORT}`);
});