
CREATE TABLE fee_refunds (
    refund_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    payment_id UUID NOT NULL
        REFERENCES fee_payments(payment_id),

    refund_reference VARCHAR(100) NOT NULL,

    refund_amount NUMERIC(12,2) NOT NULL,

    refund_reason TEXT NOT NULL,

    refund_method VARCHAR(30) NOT NULL
        CHECK (
            refund_method IN (
                'cash',
                'upi',
                'bank_transfer',
                'original_payment_method',
                'other'
            )
        ),

    refund_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (
            refund_status IN (
                'pending',
                'approved',
                'rejected',
                'processing',
                'completed',
                'cancelled'
            )
        ),

    requested_by UUID
        REFERENCES user_accounts(user_id),

    reviewed_by UUID
        REFERENCES user_accounts(user_id),

    reviewed_at TIMESTAMPTZ,

    processed_at TIMESTAMPTZ,

    transaction_reference VARCHAR(150),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT chk_fee_refund_amount
        CHECK (refund_amount > 0),

    CONSTRAINT uq_fee_refund_reference
        UNIQUE (tenant_id, refund_reference),

    CONSTRAINT chk_fee_refund_review
        CHECK (
            (reviewed_by IS NULL AND reviewed_at IS NULL)
            OR
            (reviewed_by IS NOT NULL AND reviewed_at IS NOT NULL)
        ),

    CONSTRAINT chk_fee_refund_processed
        CHECK (
            refund_status <> 'completed'
            OR processed_at IS NOT NULL
        ),

    CONSTRAINT chk_fee_refund_deleted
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

-- Validate payment and user tenant ownership.

CREATE OR REPLACE FUNCTION validate_fee_refund()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_payment_tenant_id UUID;
BEGIN
    SELECT tenant_id
    INTO v_payment_tenant_id
    FROM fee_payments
    WHERE payment_id = NEW.payment_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Fee payment does not exist or has been deleted';
    END IF;

    IF v_payment_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Refund and payment must belong to the same school';
    END IF;

    IF NEW.requested_by IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE tenant_id = NEW.tenant_id
             AND user_id = NEW.requested_by
       ) THEN
        RAISE EXCEPTION
            'Refund requester must belong to the same school';
    END IF;

    IF NEW.reviewed_by IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE tenant_id = NEW.tenant_id
             AND user_id = NEW.reviewed_by
       ) THEN
        RAISE EXCEPTION
            'Refund reviewer must belong to the same school';
    END IF;

    IF NEW.deleted_by IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE tenant_id = NEW.tenant_id
             AND user_id = NEW.deleted_by
       ) THEN
        RAISE EXCEPTION
            'Refund deleting user must belong to the same school';
    END IF;

    IF NEW.refund_status = 'completed'
       AND NEW.processed_at IS NULL THEN
        NEW.processed_at := NOW();
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_fee_refund
BEFORE INSERT OR UPDATE OF
    tenant_id,
    payment_id,
    requested_by,
    reviewed_by,
    deleted_by,
    refund_status
ON fee_refunds
FOR EACH ROW
EXECUTE FUNCTION validate_fee_refund();

CREATE INDEX idx_fee_refunds_tenant
    ON fee_refunds(tenant_id);

CREATE INDEX idx_fee_refunds_payment
    ON fee_refunds(payment_id);

CREATE INDEX idx_fee_refunds_status
    ON fee_refunds(tenant_id, refund_status);

CREATE INDEX idx_fee_refunds_created_at
    ON fee_refunds(tenant_id, created_at DESC);
