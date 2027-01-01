const service = require("./auth.service");
const { isValidLogin } = require("./auth.validation");

exports.login = async (req, res) => {
    if (!isValidLogin(req.body)) {
        return res.status(400).json({ success: false, message: "Email and password are required" });
    }

    const { data, error } = await service.login(req.body.email, req.body.password);
    if (error) {
        return res.status(401).json({ success: false, message: "Invalid email or password" });
    }

    res.json({
        success: true,
        access_token: data.session.access_token,
        refresh_token: data.session.refresh_token
    });
};

exports.me = (req, res) => res.json({ success: true, user: req.user });
