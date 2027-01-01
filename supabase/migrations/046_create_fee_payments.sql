CREATE TABLE fee_payments (
    payment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    student_fee_assignment_id UUID NOT NULL
        REFERENCES student_fee_assignments(assignment_id),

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

    received_by UUID,

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT chk_fee_payment_amount
        CHECK (payment_amount > 0),

    CONSTRAINT chk_fee_payment_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        ),

    CONSTRAINT uq_fee_payment_reference
        UNIQUE (tenant_id, payment_reference)
);

CREATE INDEX idx_fee_payments_tenant
    ON fee_payments(tenant_id);

CREATE INDEX idx_fee_payments_assignment
    ON fee_payments(student_fee_assignment_id);

CREATE INDEX idx_fee_payments_date
    ON fee_payments(payment_date);

CREATE INDEX idx_fee_payments_status
    ON fee_payments(payment_status);