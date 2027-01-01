
-- ============================================
-- Migration 049: Fee Concessions
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.fee_concessions (
    concession_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    enrollment_id UUID NOT NULL
        REFERENCES public.student_enrollments(enrollment_id)
        ON DELETE RESTRICT,

    student_fee_assignment_id UUID
        REFERENCES public.student_fee_assignments(student_fee_assignment_id)
        ON DELETE RESTRICT,

    fee_category_id UUID
        REFERENCES public.fee_categories(fee_category_id)
        ON DELETE RESTRICT,

    concession_name VARCHAR(150) NOT NULL,

    concession_type VARCHAR(20) NOT NULL
        CHECK (
            concession_type IN ('percentage', 'fixed_amount')
        ),

    concession_value NUMERIC(12,2) NOT NULL,

    reason TEXT NOT NULL,

    application_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (
            application_status IN (
                'pending',
                'approved',
                'rejected',
                'cancelled'
            )
        ),

    approved_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    approved_at TIMESTAMPTZ,

    remarks TEXT,

    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_fee_concession_name
        CHECK (BTRIM(concession_name) <> ''),

    CONSTRAINT chk_fee_concession_reason
        CHECK (BTRIM(reason) <> ''),

    CONSTRAINT chk_fee_concession_value
        CHECK (
            (
                concession_type = 'percentage'
                AND concession_value > 0
                AND concession_value <= 100
            )
            OR
            (
                concession_type = 'fixed_amount'
                AND concession_value > 0
            )
        ),

    CONSTRAINT chk_fee_concession_approval
        CHECK (
            (
                application_status = 'approved'
                AND approved_by IS NOT NULL
                AND approved_at IS NOT NULL
            )
            OR
            (
                application_status <> 'approved'
                AND approved_by IS NULL
                AND approved_at IS NULL
            )
        ),

    CONSTRAINT chk_fee_concession_deletion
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
-- Validate Fee Concession Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_fee_concession()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_enrollment_tenant UUID;
    v_enrollment_deleted BOOLEAN;

    v_assignment_tenant UUID;
    v_assignment_enrollment UUID;
    v_assignment_deleted BOOLEAN;
    v_assignment_status VARCHAR(20);

    v_category_tenant UUID;
    v_category_deleted BOOLEAN;
    v_category_status VARCHAR(20);

    v_approver_membership_status VARCHAR(20);
    v_approver_membership_deleted BOOLEAN;
BEGIN
    -- Validate enrollment.
    SELECT tenant_id, is_deleted
    INTO v_enrollment_tenant, v_enrollment_deleted
    FROM public.student_enrollments
    WHERE enrollment_id = NEW.enrollment_id
    FOR SHARE;

    IF NOT FOUND
        OR v_enrollment_deleted
        OR v_enrollment_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Invalid or deleted enrollment for this school';
    END IF;

    -- Validate optional fee assignment.
    IF NEW.student_fee_assignment_id IS NOT NULL THEN
        SELECT
            tenant_id,
            enrollment_id,
            is_deleted,
            assignment_status
        INTO
            v_assignment_tenant,
            v_assignment_enrollment,
            v_assignment_deleted,
            v_assignment_status
        FROM public.student_fee_assignments
        WHERE student_fee_assignment_id =
            NEW.student_fee_assignment_id
        FOR SHARE;

        IF NOT FOUND
            OR v_assignment_deleted
            OR v_assignment_status <> 'active'
            OR v_assignment_tenant <> NEW.tenant_id
            OR v_assignment_enrollment <> NEW.enrollment_id THEN
            RAISE EXCEPTION
                'Invalid or inactive fee assignment for this enrollment';
        END IF;
    END IF;

    -- Validate optional fee category.
    IF NEW.fee_category_id IS NOT NULL THEN
        SELECT tenant_id, is_deleted, status
        INTO
            v_category_tenant,
            v_category_deleted,
            v_category_status
        FROM public.fee_categories
        WHERE fee_category_id = NEW.fee_category_id
        FOR SHARE;

        IF NOT FOUND
            OR v_category_deleted
            OR v_category_status <> 'active'
            OR v_category_tenant <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Invalid or inactive fee category for this school';
        END IF;
    END IF;

    -- Validate approver membership when approved.
    IF NEW.application_status = 'approved' THEN
        SELECT membership_status, is_deleted
        INTO
            v_approver_membership_status,
            v_approver_membership_deleted
        FROM public.school_memberships
        WHERE user_id = NEW.approved_by
          AND tenant_id = NEW.tenant_id
        FOR SHARE;

        IF NOT FOUND
            OR v_approver_membership_deleted
            OR v_approver_membership_status <> 'active' THEN
            RAISE EXCEPTION
                'Approver must have an active membership in this school';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_fee_concession
BEFORE INSERT OR UPDATE OF
    tenant_id,
    enrollment_id,
    student_fee_assignment_id,
    fee_category_id,
    application_status,
    approved_by
ON public.fee_concessions
FOR EACH ROW
EXECUTE FUNCTION public.validate_fee_concession();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_fee_concessions_tenant
    ON public.fee_concessions (tenant_id);

CREATE INDEX idx_fee_concessions_enrollment
    ON public.fee_concessions (enrollment_id);

CREATE INDEX idx_fee_concessions_assignment
    ON public.fee_concessions (student_fee_assignment_id)
    WHERE student_fee_assignment_id IS NOT NULL;

CREATE INDEX idx_fee_concessions_category
    ON public.fee_concessions (fee_category_id)
    WHERE fee_category_id IS NOT NULL;

CREATE INDEX idx_fee_concessions_status
    ON public.fee_concessions (tenant_id, application_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_concessions_deleted
    ON public.fee_concessions (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_fee_concessions_updated_at
BEFORE UPDATE ON public.fee_concessions
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.fee_concessions ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 049
-- ============================================
