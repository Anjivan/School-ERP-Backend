CREATE TABLE fee_payment_allocations (
    allocation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    payment_id UUID NOT NULL
        REFERENCES fee_payments(payment_id),

    installment_id UUID NOT NULL
        REFERENCES fee_installments(installment_id),

    allocated_amount NUMERIC(12,2) NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT chk_allocation_amount
        CHECK (allocated_amount > 0),

    CONSTRAINT chk_allocation_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_fee_payment_allocations_tenant
    ON fee_payment_allocations(tenant_id);

CREATE INDEX idx_fee_payment_allocations_payment
    ON fee_payment_allocations(payment_id);

CREATE INDEX idx_fee_payment_allocations_installment
    ON fee_payment_allocations(installment_id);