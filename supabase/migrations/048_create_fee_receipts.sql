CREATE TABLE fee_receipts (
    receipt_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    payment_id UUID NOT NULL
        REFERENCES fee_payments(payment_id),

    receipt_number VARCHAR(100) NOT NULL,

    receipt_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    receipt_status VARCHAR(20) NOT NULL DEFAULT 'issued'
        CHECK (
            receipt_status IN (
                'issued',
                'cancelled',
                'reissued'
            )
        ),

    issued_by UUID,

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT uq_fee_receipt_number
        UNIQUE (tenant_id, receipt_number),

    CONSTRAINT uq_fee_receipt_payment
        UNIQUE (payment_id),

    CONSTRAINT chk_fee_receipt_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_fee_receipts_tenant
    ON fee_receipts(tenant_id);

CREATE INDEX idx_fee_receipts_payment
    ON fee_receipts(payment_id);

CREATE INDEX idx_fee_receipts_date
    ON fee_receipts(receipt_date);