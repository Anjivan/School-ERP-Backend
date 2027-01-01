const { createClient } = require("@supabase/supabase-js");

function createSupabase(token) {
    return createClient(process.env.SUPABASE_URL, process.env.SUPABASE_ANON_KEY, {
        auth: { persistSession: false, autoRefreshToken: false },
        global: token ? { headers: { Authorization: `Bearer ${token}` } } : {}
    });
}

module.exports = createSupabase;
