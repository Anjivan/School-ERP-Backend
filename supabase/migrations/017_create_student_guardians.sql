
-- ============================================
-- Migration 017: Create Student Guardians Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.student_guardians (

    -- Primary identification
    student_guardian_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_student_guardians_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Student relationship
    student_id UUID NOT NULL,

    CONSTRAINT fk_student_guardians_student
        FOREIGN KEY (student_id)
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

    -- Guardian relationship
    guardian_id UUID NOT NULL,

    CONSTRAINT fk_student_guardians_guardian
        FOREIGN KEY (guardian_id)
        REFERENCES public.guardians(guardian_id)
        ON DELETE RESTRICT,

    -- Relationship with student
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

    -- Primary guardian identification
    is_primary BOOLEAN NOT NULL DEFAULT FALSE,

    -- Emergency contact identification
    is_emergency_contact BOOLEAN NOT NULL DEFAULT FALSE,

    -- Student pickup permission
    can_pickup_student BOOLEAN NOT NULL DEFAULT FALSE,

    -- Notification permission
    receives_notifications BOOLEAN NOT NULL DEFAULT TRUE,

    -- Relationship status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'inactive')
        ),

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Prevent duplicate student-guardian relationships,
    -- including soft-deleted relationships.
    CONSTRAINT uq_student_guardians_relationship
        UNIQUE (student_id, guardian_id),

    -- Deletion consistency
    CONSTRAINT chk_student_guardians_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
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
    student_tenant_id UUID;
    student_deleted BOOLEAN;

    guardian_tenant_id UUID;
    guardian_deleted BOOLEAN;
BEGIN

    -- Validate student ownership
    SELECT tenant_id, is_deleted
    INTO student_tenant_id, student_deleted
    FROM public.students
    WHERE student_id = NEW.student_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student does not exist';
    END IF;

    IF student_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Student belongs to another school';
    END IF;

    IF student_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot link a guardian to a deleted student';
    END IF;

    -- Validate guardian ownership
    SELECT tenant_id, is_deleted
    INTO guardian_tenant_id, guardian_deleted
    FROM public.guardians
    WHERE guardian_id = NEW.guardian_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Guardian does not exist';
    END IF;

    IF guardian_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Guardian belongs to another school';
    END IF;

    IF guardian_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot link a deleted guardian';
    END IF;

    RETURN NEW;

END;
$$;

-- Validate relationships before insertion or updates
CREATE TRIGGER trg_validate_student_guardian
BEFORE INSERT OR UPDATE OF tenant_id, student_id, guardian_id
ON public.student_guardians
FOR EACH ROW
EXECUTE FUNCTION public.validate_student_guardian();

-- ============================================
-- Primary Guardian Constraint
-- ============================================

-- A student can have only one active primary guardian.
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
ON public.student_guardians (tenant_id, status);

CREATE INDEX idx_student_guardians_deleted
ON public.student_guardians (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 017
-- ============================================
