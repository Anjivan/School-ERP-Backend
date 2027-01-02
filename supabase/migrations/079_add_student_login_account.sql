
-- ============================================================
-- Migration 078: Add Student Login Account Relationship
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================

-- A student can optionally have an individual ERP login.
-- The login identity is maintained in user_accounts and
-- ultimately references Supabase auth.users.

ALTER TABLE public.students
ADD COLUMN user_id UUID;

-- Link student login account to the central user account.
ALTER TABLE public.students
ADD CONSTRAINT fk_students_user_account
FOREIGN KEY (user_id)
REFERENCES public.user_accounts(user_id)
ON DELETE RESTRICT;

-- One user account can be linked to only one student
-- within the same school.
--
-- Multiple students without login accounts are allowed
-- because NULL values are excluded from this index.
CREATE UNIQUE INDEX uq_students_tenant_user
ON public.students (tenant_id, user_id)
WHERE user_id IS NOT NULL;

-- Index for student login account lookups.
CREATE INDEX idx_students_user_id
ON public.students (user_id)
WHERE user_id IS NOT NULL;

COMMENT ON COLUMN public.students.user_id IS
'Optional ERP login account linked to this student through public.user_accounts.';

-- ============================================================
-- END OF MIGRATION 078
-- ============================================================
