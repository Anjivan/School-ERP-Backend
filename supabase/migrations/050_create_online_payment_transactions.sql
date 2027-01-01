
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

    CONSTRAINT chk_online_transaction_currency
        CHECK (currency_code = UPPER(currency_code)),

    CONSTRAINT uq_gateway_order
        UNIQUE (tenant_id, gateway_provider, gateway_order_id)
);

-- Validate that the linked fee payment belongs to the same school.

CREATE OR REPLACE FUNCTION validate_online_payment_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_payment_tenant_id UUID;
    v_payment_status VARCHAR(20);
BEGIN
    IF NEW.payment_id IS NOT NULL THEN

        SELECT tenant_id, payment_status
        INTO v_payment_tenant_id, v_payment_status
        FROM fee_payments
        WHERE payment_id = NEW.payment_id
          AND is_deleted = FALSE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Linked fee payment does not exist or has been deleted';
        END IF;

        IF v_payment_tenant_id <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Online transaction and fee payment must belong to the same school';
        END IF;

        IF NEW.transaction_status = 'successful'
           AND v_payment_status <> 'completed' THEN
            RAISE EXCEPTION
                'A successful online transaction must link to a completed fee payment';
        END IF;

    END IF;

    IF NEW.transaction_status = 'successful'
       AND NEW.completed_at IS NULL THEN
        NEW.completed_at := NOW();
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_online_payment_transaction
BEFORE INSERT OR UPDATE OF
    tenant_id,
    payment_id,
    transaction_status
ON online_payment_transactions
FOR EACH ROW
EXECUTE FUNCTION validate_online_payment_transaction();

-- Indexes

CREATE INDEX idx_online_transactions_tenant
    ON online_payment_transactions(tenant_id);

CREATE INDEX idx_online_transactions_payment
    ON online_payment_transactions(payment_id);

CREATE INDEX idx_online_transactions_gateway_id
    ON online_payment_transactions(gateway_transaction_id);

CREATE INDEX idx_online_transactions_status
    ON online_payment_transactions(transaction_status);

CREATE INDEX idx_online_transactions_initiated_at
    ON online_payment_transactions(initiated_at);

-- Prevent duplicate gateway transaction IDs within a school/provider.

CREATE UNIQUE INDEX uq_online_gateway_transaction
    ON online_payment_transactions(
        tenant_id,
        gateway_provider,
        gateway_transaction_id
    )
    WHERE gateway_transaction_id IS NOT NULL;
