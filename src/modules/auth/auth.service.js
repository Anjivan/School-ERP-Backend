const createSupabase = require("../../config/supabase");

exports.login = (email, password) =>
    createSupabase().auth.signInWithPassword({ email, password });
