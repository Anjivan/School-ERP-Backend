
-- =====================================================
-- Migration 046: Create Fee Payments
-- =====================================================

CREATE TABLE fee_payments (

    payment_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    student_fee_assignment_id UUID NOT NULL
        REFERENCES student_fee_assignments(student_fee_assignment_id),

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
        REFERENCES user_accounts(user_id),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT chk_fee_payment_amount
        CHECK (payment_amount > 0),

    CONSTRAINT chk_fee_payment_deletion
        CHECK (
            (
                is_deleted = FALSE
                AND deleted_at IS NULL
            )
            OR
            (
                is_deleted = TRUE
                AND deleted_at IS NOT NULL
            )
        ),

    CONSTRAINT uq_fee_payment_reference
        UNIQUE (tenant_id, payment_reference)
);


-- =====================================================
-- Validate Fee Payment Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_fee_payment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_assignment_tenant UUID;
    v_assignment_deleted BOOLEAN;
BEGIN

    SELECT tenant_id, is_deleted
    INTO v_assignment_tenant, v_assignment_deleted
    FROM student_fee_assignments
    WHERE student_fee_assignment_id =
          NEW.student_fee_assignment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid student fee assignment.';
    END IF;

    IF v_assignment_deleted THEN
        RAISE EXCEPTION
            'Cannot record payments against a deleted fee assignment.';
    END IF;

    IF NEW.tenant_id <> v_assignment_tenant THEN
        RAISE EXCEPTION
            'Fee payment and student fee assignment must belong to the same school.';
    END IF;

    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_fee_payment

BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_fee_assignment_id

ON fee_payments

FOR EACH ROW

EXECUTE FUNCTION validate_fee_payment();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_fee_payments_tenant
    ON fee_payments(tenant_id);

CREATE INDEX idx_fee_payments_assignment
    ON fee_payments(student_fee_assignment_id);

CREATE INDEX idx_fee_payments_date
    ON fee_payments(payment_date);

CREATE INDEX idx_fee_payments_status
    ON fee_payments(payment_status);

CREATE INDEX idx_fee_payments_deleted
    ON fee_payments(is_deleted);


-- =====================================================
-- End of Migration 046
-- =====================================================
