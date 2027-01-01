
-- =====================================================
-- Migration 047: Create Fee Payment Allocations
-- =====================================================

CREATE TABLE fee_payment_allocations (

    allocation_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    payment_id UUID NOT NULL
        REFERENCES fee_payments(payment_id),

    fee_installment_id UUID NOT NULL
        REFERENCES fee_installments(fee_installment_id),

    allocated_amount NUMERIC(12,2) NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT chk_fee_allocation_amount
        CHECK (allocated_amount > 0),

    CONSTRAINT chk_fee_allocation_deletion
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
        )
);


-- =====================================================
-- Validate Fee Payment Allocation Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_fee_payment_allocation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_payment_tenant UUID;
    v_payment_assignment UUID;
    v_payment_status VARCHAR(20);
    v_payment_deleted BOOLEAN;

    v_installment_tenant UUID;
    v_installment_assignment UUID;
    v_installment_deleted BOOLEAN;
BEGIN

    -- Validate payment
    SELECT
        tenant_id,
        student_fee_assignment_id,
        payment_status,
        is_deleted
    INTO
        v_payment_tenant,
        v_payment_assignment,
        v_payment_status,
        v_payment_deleted
    FROM fee_payments
    WHERE payment_id = NEW.payment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid fee payment.';
    END IF;

    IF v_payment_deleted THEN
        RAISE EXCEPTION
            'Cannot allocate a deleted payment.';
    END IF;

    IF v_payment_status <> 'completed' THEN
        RAISE EXCEPTION
            'Only completed payments can be allocated.';
    END IF;


    -- Validate installment
    SELECT
        tenant_id,
        student_fee_assignment_id,
        is_deleted
    INTO
        v_installment_tenant,
        v_installment_assignment,
        v_installment_deleted
    FROM fee_installments
    WHERE fee_installment_id = NEW.fee_installment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid fee installment.';
    END IF;

    IF v_installment_deleted THEN
        RAISE EXCEPTION
            'Cannot allocate payment to a deleted installment.';
    END IF;


    -- Validate school ownership
    IF NEW.tenant_id <> v_payment_tenant
       OR NEW.tenant_id <> v_installment_tenant THEN

        RAISE EXCEPTION
            'Payment and installment must belong to the same school.';

    END IF;


    -- Validate assignment ownership
    IF v_payment_assignment <> v_installment_assignment THEN

        RAISE EXCEPTION
            'Payment and installment must belong to the same student fee assignment.';

    END IF;

    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_fee_payment_allocation

BEFORE INSERT OR UPDATE OF
    tenant_id,
    payment_id,
    fee_installment_id

ON fee_payment_allocations

FOR EACH ROW

EXECUTE FUNCTION validate_fee_payment_allocation();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_fee_payment_allocations_tenant
    ON fee_payment_allocations(tenant_id);

CREATE INDEX idx_fee_payment_allocations_payment
    ON fee_payment_allocations(payment_id);

CREATE INDEX idx_fee_payment_allocations_installment
    ON fee_payment_allocations(fee_installment_id);

CREATE INDEX idx_fee_payment_allocations_deleted
    ON fee_payment_allocations(is_deleted);


-- =====================================================
-- End of Migration 047
-- =====================================================
