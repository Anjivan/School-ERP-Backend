const text = (v) => (typeof v === "string" ? v.trim() : "");

exports.readLogin = (body = {}) => {
    const email = text(body.email).toLowerCase();
    let phone = text(body.mobile).replace(/[\s-]/g, "");
    if (/^\d{10}$/.test(phone)) phone = `+91${phone}`;
    const password = typeof body.password === "string" ? body.password : "";
    if (!password || (!email && !phone)) return null;
    return email ? { email, password } : { phone, password };
};