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

    CONSTRAINT chk_fee_refund_amount
        CHECK (refund_amount > 0),

    CONSTRAINT uq_fee_refund_reference
        UNIQUE (tenant_id, refund_reference),

    CONSTRAINT chk_fee_refund_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_fee_refunds_tenant
    ON fee_refunds(tenant_id);

CREATE INDEX idx_fee_refunds_payment
    ON fee_refunds(payment_id);

CREATE INDEX idx_fee_refunds_status
    ON fee_refunds(tenant_id, refund_status);