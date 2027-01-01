-- Run only on a test database. Everything is rolled back at the end.
BEGIN;

INSERT INTO auth.users (id) VALUES
    ('00000000-0000-0000-0000-00000000000a'),
    ('00000000-0000-0000-0000-00000000000b');
INSERT INTO public.user_accounts (user_id, full_name) VALUES
    ('00000000-0000-0000-0000-00000000000a', 'User A'),
    ('00000000-0000-0000-0000-00000000000b', 'User B');
INSERT INTO public.schools (tenant_id, school_code, school_name) VALUES
    ('00000000-0000-0000-0000-0000000000a1', 'TESTA', 'Test School A'),
    ('00000000-0000-0000-0000-0000000000b1', 'TESTB', 'Test School B');
INSERT INTO public.school_memberships (user_id, tenant_id) VALUES
    ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1'),
    ('00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b1');

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);

DO $$
BEGIN
    IF (SELECT string_agg(full_name, ',') FROM public.user_accounts) IS DISTINCT FROM 'User A' THEN
        RAISE EXCEPTION 'FAIL: wrong accounts visible';
    END IF;
    IF (SELECT string_agg(school_code, ',') FROM public.schools) IS DISTINCT FROM 'TESTA' THEN
        RAISE EXCEPTION 'FAIL: wrong schools visible';
    END IF;
    IF (SELECT count(*) FROM public.school_memberships) <> 1 THEN
        RAISE EXCEPTION 'FAIL: wrong memberships visible';
    END IF;
    RAISE NOTICE 'PASS: each user sees only their own school';
END $$;

ROLLBACK;
