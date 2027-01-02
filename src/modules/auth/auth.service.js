const createSupabase = require("../../config/supabase");

exports.login = (credentials) =>
    createSupabase().auth.signInWithPassword(credentials);

exports.refresh = (refresh_token) =>
    createSupabase().auth.refreshSession({ refresh_token });

exports.logout = (token) =>
    createSupabase().auth.admin.signOut(token, "local");