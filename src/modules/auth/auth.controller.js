const service = require("./auth.service");
const { readLogin } = require("./auth.validation");

const fail = (res, status, code, message) =>
    res.status(status).json({ success: false, message, error: { code, details: [] } });

const sendSession = (res, message, session) =>
    res.json({
        success: true,
        message,
        data: {
            access_token: session.access_token,
            refresh_token: session.refresh_token
        }
    });

exports.login = async (req, res) => {
    const credentials = readLogin(req.body);
    if (!credentials) {
        return fail(res, 400, "VALIDATION_ERROR", "Email or mobile, and password, are required");
    }
    const { data, error } = await service.login(credentials);
    if (error) return fail(res, 401, "INVALID_LOGIN", "Invalid login details");
    sendSession(res, "Login successful", data.session);
};

exports.refresh = async (req, res) => {
    const token = req.body?.refresh_token;
    if (!token) return fail(res, 400, "VALIDATION_ERROR", "refresh_token is required");
    const { data, error } = await service.refresh(token);
    if (error) return fail(res, 401, "INVALID_TOKEN", "Please log in again");
    sendSession(res, "Session refreshed", data.session);
};

exports.logout = async (req, res) => {
    const { error } = await service.logout(req.headers.authorization.split(" ")[1]);
    if (error) throw error;
    res.json({ success: true, message: "Logged out", data: {} });
};

exports.me = (req, res) =>
    res.json({ success: true, message: "Profile loaded", data: { user: req.user } });