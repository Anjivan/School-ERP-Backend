
-- ============================================
-- Migration 044: Fee Installments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.fee_installments (
    fee_installment_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    student_fee_assignment_id UUID NOT NULL
        REFERENCES public.student_fee_assignments(student_fee_assignment_id)
        ON DELETE RESTRICT,

    installment_number INTEGER NOT NULL,
    installment_name VARCHAR(100) NOT NULL,

    installment_amount NUMERIC(12,2) NOT NULL,
    due_date DATE NOT NULL,

    installment_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (
            installment_status IN (
                'pending',
                'partially_paid',
                'paid',
                'overdue',
                'cancelled'
            )
        ),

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

    CONSTRAINT uq_fee_installment_number
        UNIQUE (
            student_fee_assignment_id,
            installment_number
        ),

    CONSTRAINT chk_fee_installment_number
        CHECK (installment_number > 0),

    CONSTRAINT chk_fee_installment_amount
        CHECK (installment_amount >= 0),

    CONSTRAINT chk_fee_installment_name
        CHECK (BTRIM(installment_name) <> ''),

    CONSTRAINT chk_fee_installment_remarks
        CHECK (
            remarks IS NULL OR BTRIM(remarks) <> ''
        ),

    CONSTRAINT chk_fee_installment_deletion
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
-- Validate Fee Installment Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_fee_installment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_assignment_tenant UUID;
    v_assignment_deleted BOOLEAN;
    v_assignment_status VARCHAR(20);
BEGIN
    SELECT
        tenant_id,
        is_deleted,
        assignment_status
    INTO
        v_assignment_tenant,
        v_assignment_deleted,
        v_assignment_status
    FROM public.student_fee_assignments
    WHERE student_fee_assignment_id =
          NEW.student_fee_assignment_id
    FOR SHARE;

    IF NOT FOUND
        OR v_assignment_deleted
        OR v_assignment_status <> 'active' THEN
        RAISE EXCEPTION
            'Fee installments require an active, non-deleted student fee assignment';
    END IF;

    IF NEW.tenant_id <> v_assignment_tenant THEN
        RAISE EXCEPTION
            'Fee installment and assignment must belong to the same school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_fee_installment
BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_fee_assignment_id
ON public.fee_installments
FOR EACH ROW
EXECUTE FUNCTION public.validate_fee_installment();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_fee_installments_tenant
    ON public.fee_installments (tenant_id);

CREATE INDEX idx_fee_installments_assignment
    ON public.fee_installments (student_fee_assignment_id);

CREATE INDEX idx_fee_installments_due_date
    ON public.fee_installments (tenant_id, due_date)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_installments_status
    ON public.fee_installments (tenant_id, installment_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_installments_deleted
    ON public.fee_installments (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_fee_installments_updated_at
BEFORE UPDATE ON public.fee_installments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.fee_installments ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 044
-- ============================================
