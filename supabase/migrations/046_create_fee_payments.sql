
-- ============================================
-- Migration 046: Fee Payments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.fee_payments (
    payment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    student_fee_assignment_id UUID NOT NULL
        REFERENCES public.student_fee_assignments(student_fee_assignment_id)
        ON DELETE RESTRICT,

    payment_reference VARCHAR(100) NOT NULL,

    payment_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    payment_amount NUMERIC(12,2) NOT NULL,

    payment_method VARCHAR(30) NOT NULL
        CHECK (
            payment_method IN (
                'cash',
                'upi',
                'bank_transfer',
                'cheque',
                'online',
                'other'
            )
        ),

    transaction_reference VARCHAR(150),

    payment_status VARCHAR(20) NOT NULL DEFAULT 'completed'
        CHECK (
            payment_status IN (
                'pending',
                'completed',
                'failed',
                'cancelled',
                'refunded'
            )
        ),

    received_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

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

    CONSTRAINT uq_fee_payment_reference
        UNIQUE (tenant_id, payment_reference),

    CONSTRAINT chk_fee_payment_reference
        CHECK (
            BTRIM(payment_reference) <> ''
        ),

    CONSTRAINT chk_fee_payment_amount
        CHECK (payment_amount > 0),

    CONSTRAINT chk_fee_payment_transaction_reference
        CHECK (
            transaction_reference IS NULL
            OR BTRIM(transaction_reference) <> ''
        ),

    CONSTRAINT chk_fee_payment_remarks
        CHECK (
            remarks IS NULL OR BTRIM(remarks) <> ''
        ),

    CONSTRAINT chk_fee_payment_deletion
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
-- Validate Fee Payment Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_fee_payment()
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
            'Payments require an active, non-deleted student fee assignment';
    END IF;

    IF NEW.tenant_id <> v_assignment_tenant THEN
        RAISE EXCEPTION
            'Payment and student fee assignment must belong to the same school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_fee_payment
BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_fee_assignment_id
ON public.fee_payments
FOR EACH ROW
EXECUTE FUNCTION public.validate_fee_payment();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_fee_payments_tenant
    ON public.fee_payments (tenant_id);

CREATE INDEX idx_fee_payments_assignment
    ON public.fee_payments (student_fee_assignment_id);

CREATE INDEX idx_fee_payments_date
    ON public.fee_payments (tenant_id, payment_date DESC)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_payments_status
    ON public.fee_payments (tenant_id, payment_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_payments_deleted
    ON public.fee_payments (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

CREATE INDEX idx_fee_payments_transaction_reference
    ON public.fee_payments (tenant_id, transaction_reference)
    WHERE transaction_reference IS NOT NULL;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_fee_payments_updated_at
BEFORE UPDATE ON public.fee_payments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.fee_payments ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 046
-- ============================================
