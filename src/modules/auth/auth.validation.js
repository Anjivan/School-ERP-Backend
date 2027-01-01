exports.isValidLogin = ({ email, password } = {}) =>
    typeof email === "string" && typeof password === "string" && !!email && !!password;
