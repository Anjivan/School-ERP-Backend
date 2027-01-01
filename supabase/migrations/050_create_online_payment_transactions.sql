
-- ============================================
-- Migration 050: Online Payment Transactions
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.online_payment_transactions (
    online_transaction_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    payment_id UUID
        REFERENCES public.fee_payments(payment_id)
        ON DELETE RESTRICT,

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

    CONSTRAINT uq_gateway_order
        UNIQUE (
            tenant_id,
            gateway_provider,
            gateway_order_id
        ),

    CONSTRAINT chk_online_gateway_provider
        CHECK (
            BTRIM(gateway_provider) <> ''
        ),

    CONSTRAINT chk_online_gateway_order
        CHECK (
            BTRIM(gateway_order_id) <> ''
        ),

    CONSTRAINT chk_online_gateway_transaction_id
        CHECK (
            gateway_transaction_id IS NULL
            OR BTRIM(gateway_transaction_id) <> ''
        ),

    CONSTRAINT chk_online_transaction_amount
        CHECK (transaction_amount > 0),

    CONSTRAINT chk_online_transaction_currency
        CHECK (
            currency_code = UPPER(currency_code)
            AND currency_code ~ '^[A-Z]{3}$'
        ),

    CONSTRAINT chk_online_transaction_completion
        CHECK (
            (
                transaction_status IN ('successful', 'refunded')
                AND completed_at IS NOT NULL
            )
            OR
            (
                transaction_status NOT IN ('successful', 'refunded')
                AND completed_at IS NULL
            )
        ),

    CONSTRAINT chk_online_transaction_failure_reason
        CHECK (
            failure_reason IS NULL
            OR BTRIM(failure_reason) <> ''
        )
);

-- ============================================
-- Validate Online Payment Transaction
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_online_payment_transaction()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_payment_tenant UUID;
    v_payment_amount NUMERIC(12,2);
    v_payment_status VARCHAR(20);
    v_payment_deleted BOOLEAN;
BEGIN
    IF NEW.payment_id IS NOT NULL THEN

        SELECT
            tenant_id,
            payment_amount,
            payment_status,
            is_deleted
        INTO
            v_payment_tenant,
            v_payment_amount,
            v_payment_status,
            v_payment_deleted
        FROM public.fee_payments
        WHERE payment_id = NEW.payment_id
        FOR SHARE;

        IF NOT FOUND OR v_payment_deleted THEN
            RAISE EXCEPTION
                'Linked fee payment does not exist or has been deleted';
        END IF;

        IF v_payment_tenant <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Online transaction and fee payment must belong to the same school';
        END IF;

        IF v_payment_amount <> NEW.transaction_amount THEN
            RAISE EXCEPTION
                'Online transaction amount must match the linked fee payment';
        END IF;

        IF NEW.transaction_status IN ('successful', 'refunded')
            AND v_payment_status NOT IN ('completed', 'refunded') THEN
            RAISE EXCEPTION
                'Successful or refunded transaction requires a completed or refunded fee payment';
        END IF;

    END IF;

    -- Payment is created after gateway verification.
    -- Therefore a successful gateway transaction may initially
    -- have payment_id NULL.

    IF NEW.transaction_status IN ('successful', 'refunded')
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
    transaction_amount,
    transaction_status
ON public.online_payment_transactions
FOR EACH ROW
EXECUTE FUNCTION public.validate_online_payment_transaction();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_online_transactions_tenant
    ON public.online_payment_transactions (tenant_id);

CREATE INDEX idx_online_transactions_payment
    ON public.online_payment_transactions (payment_id)
    WHERE payment_id IS NOT NULL;

CREATE INDEX idx_online_transactions_status
    ON public.online_payment_transactions (
        tenant_id,
        transaction_status
    );

CREATE INDEX idx_online_transactions_initiated_at
    ON public.online_payment_transactions (
        tenant_id,
        initiated_at DESC
    );

CREATE UNIQUE INDEX uq_online_gateway_transaction
    ON public.online_payment_transactions (
        tenant_id,
        gateway_provider,
        gateway_transaction_id
    )
    WHERE gateway_transaction_id IS NOT NULL;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_online_transactions_updated_at
BEFORE UPDATE ON public.online_payment_transactions
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.online_payment_transactions
ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 050
-- ============================================
