const { createClient } = require("@supabase/supabase-js");

// Secret key with full access. Use only on the server.
module.exports = () =>
    createClient(process.env.SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY, {
        auth: { persistSession: false, autoRefreshToken: false }
    });