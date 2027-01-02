-- Migration 092: give the server and logged-in users access to the tables
-- (new Supabase projects no longer do this automatically)

GRANT USAGE ON SCHEMA public TO authenticated, service_role;

-- The server (secret key)
GRANT ALL ON ALL TABLES IN SCHEMA public TO service_role;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO service_role;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO service_role;

-- Logged-in users: row-level security decides which rows they may touch
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM anon;
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO authenticated;

-- Functions: users may only run the yes/no permission checks
DO $$
DECLARE
    f RECORD;
BEGIN
    FOR f IN
        SELECT p.oid::regprocedure AS name, p.prorettype = 'boolean'::regtype AS is_check
        FROM pg_proc p
        WHERE p.pronamespace = 'public'::regnamespace
          AND NOT EXISTS (SELECT 1 FROM pg_depend d
                          WHERE d.objid = p.oid AND d.deptype = 'e')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon, authenticated', f.name);
        IF f.is_check THEN
            EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', f.name);
        END IF;
    END LOOP;
END;
$$;