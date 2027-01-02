// After 5 wrong passwords, wait 15 minutes. Counts are kept in the server's memory.
const attempts = new Map();
const WINDOW = 15 * 60 * 1000;
const LIMIT = 5;

module.exports = (req, res, next) => {
    const b = req.body || {};
    const who = [b.email, b.mobile, b.school_code, b.admission_number]
        .map((v) => String(v || "").trim().toLowerCase()).join("|");
    const key = `${req.ip}|${who}`;
    const now = Date.now();

    let entry = attempts.get(key);
    if (!entry || now > entry.resetAt) entry = { count: 0, resetAt: now + WINDOW };

    if (entry.count >= LIMIT) {
        return res.status(429).json({
            success: false, message: "Too many attempts. Please try again after 15 minutes."
        });
    }

    entry.count += 1; // counted now, so many requests at once cannot slip through
    attempts.set(key, entry);

    res.on("finish", () => {
        if (res.statusCode < 400) attempts.delete(key);
    });

    // Remove old entries so memory does not keep growing
    if (attempts.size > 10000) {
        for (const [k, v] of attempts) if (now > v.resetAt) attempts.delete(k);
    }
    next();
};