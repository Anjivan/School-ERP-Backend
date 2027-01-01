CREATE TABLE online_payment_transactions (
    online_transaction_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    payment_id UUID
        REFERENCES fee_payments(payment_id),

    gateway_provider VARCHAR(50) NOT NULL,

    gateway_order_id VARCHAR(150) NOT NULL,

    gateway_transaction_id VARCHAR(150),

    transaction_amount NUMERIC(12,2) NOT NULL,

    currency_code VARCHAR(3) NOT NULL DEFAULT 'INR',

    transaction_status VARCHAR(20) NOT NULL DEFAULT 'initiated'
        CHECK (
            transaction_status IN (
                'initiated',
                'pending',
                'successful',
                'failed',
                'cancelled',
                'refunded'
            )
        ),

    gateway_response JSONB,

    initiated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    completed_at TIMESTAMPTZ,

    failure_reason TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_online_transaction_amount
        CHECK (transaction_amount > 0),

    CONSTRAINT uq_gateway_order
        UNIQUE (tenant_id, gateway_provider, gateway_order_id)
);

CREATE INDEX idx_online_transactions_tenant
    ON online_payment_transactions(tenant_id);

CREATE INDEX idx_online_transactions_payment
    ON online_payment_transactions(payment_id);

CREATE INDEX idx_online_transactions_gateway_id
    ON online_payment_transactions(gateway_transaction_id);

CREATE INDEX idx_online_transactions_status
    ON online_payment_transactions(transaction_status);