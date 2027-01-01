
-- ============================================
-- Migration 017: Create Student Guardians Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.student_guardians (
    student_guardian_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    student_id UUID NOT NULL
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

    guardian_id UUID NOT NULL
        REFERENCES public.guardians(guardian_id)
        ON DELETE RESTRICT,

    relationship_type VARCHAR(30) NOT NULL
        CHECK (
            relationship_type IN (
                'father',
                'mother',
                'legal_guardian',
                'grandfather',
                'grandmother',
                'brother',
                'sister',
                'uncle',
                'aunt',
                'other'
            )
        ),

    is_primary BOOLEAN NOT NULL DEFAULT FALSE,
    is_emergency_contact BOOLEAN NOT NULL DEFAULT FALSE,
    can_pickup_student BOOLEAN NOT NULL DEFAULT FALSE,
    receives_notifications BOOLEAN NOT NULL DEFAULT TRUE,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    -- Audit information
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_student_guardians_relationship
        UNIQUE (student_id, guardian_id),

    CONSTRAINT chk_student_guardians_deletion_status
        CHECK (
            (
                is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL
            )
            OR
            (
                is_deleted = TRUE
                AND deleted_at IS NOT NULL
                AND deleted_by IS NOT NULL
            )
        )
);

-- ============================================
-- Tenant and Relationship Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_student_guardian()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_student_tenant_id UUID;
    v_student_deleted BOOLEAN;

    v_guardian_tenant_id UUID;
    v_guardian_deleted BOOLEAN;
BEGIN
    -- Lock student while validating to prevent a concurrent
    -- update or soft deletion during relationship creation.
    SELECT tenant_id, is_deleted
    INTO v_student_tenant_id, v_student_deleted
    FROM public.students
    WHERE student_id = NEW.student_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student does not exist';
    END IF;

    IF v_student_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Student belongs to another school';
    END IF;

    IF v_student_deleted THEN
        RAISE EXCEPTION 'Cannot link a guardian to a deleted student';
    END IF;

    -- Lock guardian while validating.
    SELECT tenant_id, is_deleted
    INTO v_guardian_tenant_id, v_guardian_deleted
    FROM public.guardians
    WHERE guardian_id = NEW.guardian_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Guardian does not exist';
    END IF;

    IF v_guardian_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Guardian belongs to another school';
    END IF;

    IF v_guardian_deleted THEN
        RAISE EXCEPTION 'Cannot link a deleted guardian';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_student_guardian
BEFORE INSERT OR UPDATE OF tenant_id, student_id, guardian_id
ON public.student_guardians
FOR EACH ROW
EXECUTE FUNCTION public.validate_student_guardian();

-- ============================================
-- Primary Guardian Constraint
-- ============================================

-- Only one active, non-deleted primary guardian per student.
CREATE UNIQUE INDEX uq_student_guardians_primary
ON public.student_guardians (tenant_id, student_id)
WHERE is_primary = TRUE
  AND is_deleted = FALSE
  AND status = 'active';

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_student_guardians_tenant_id
    ON public.student_guardians (tenant_id);

CREATE INDEX idx_student_guardians_student_id
    ON public.student_guardians (student_id);

CREATE INDEX idx_student_guardians_guardian_id
    ON public.student_guardians (guardian_id);

CREATE INDEX idx_student_guardians_relationship
    ON public.student_guardians (tenant_id, relationship_type);

CREATE INDEX idx_student_guardians_status
    ON public.student_guardians (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_student_guardians_deleted
    ON public.student_guardians (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_student_guardians_updated_at
BEFORE UPDATE ON public.student_guardians
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.student_guardians ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 017
-- ============================================
