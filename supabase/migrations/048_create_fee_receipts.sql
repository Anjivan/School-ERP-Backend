
-- ============================================
-- Migration 048: Fee Receipts
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.fee_receipts (
    receipt_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    payment_id UUID NOT NULL
        REFERENCES public.fee_payments(payment_id)
        ON DELETE RESTRICT,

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

    issued_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    remarks TEXT,

    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_fee_receipt_number
        UNIQUE (tenant_id, receipt_number),

    CONSTRAINT chk_fee_receipt_number
        CHECK (
            receipt_number = BTRIM(receipt_number)
            AND receipt_number <> ''
        ),

    CONSTRAINT chk_fee_receipt_remarks
        CHECK (
            remarks IS NULL OR BTRIM(remarks) <> ''
        ),

    CONSTRAINT chk_fee_receipt_deletion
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

-- ============================================
-- Only one currently issued receipt per payment
-- Historical cancelled/reissued receipts remain.
-- ============================================

CREATE UNIQUE INDEX uq_fee_receipt_current_payment
    ON public.fee_receipts (payment_id)
    WHERE receipt_status = 'issued'
      AND is_deleted = FALSE;

-- ============================================
-- Validate Fee Receipt
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_fee_receipt()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_payment_tenant UUID;
    v_payment_status VARCHAR(20);
    v_payment_deleted BOOLEAN;
BEGIN
    SELECT
        tenant_id,
        payment_status,
        is_deleted
    INTO
        v_payment_tenant,
        v_payment_status,
        v_payment_deleted
    FROM public.fee_payments
    WHERE payment_id = NEW.payment_id
    FOR SHARE;

    IF NOT FOUND OR v_payment_deleted THEN
        RAISE EXCEPTION
            'Receipt requires an existing non-deleted payment';
    END IF;

    IF v_payment_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Receipt and payment must belong to the same school';
    END IF;

    IF v_payment_status NOT IN ('completed', 'refunded') THEN
        RAISE EXCEPTION
            'Receipt can only be issued for a completed or refunded payment';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_fee_receipt
BEFORE INSERT OR UPDATE OF
    tenant_id,
    payment_id
ON public.fee_receipts
FOR EACH ROW
EXECUTE FUNCTION public.validate_fee_receipt();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_fee_receipts_tenant
    ON public.fee_receipts (tenant_id);

CREATE INDEX idx_fee_receipts_payment
    ON public.fee_receipts (payment_id);

CREATE INDEX idx_fee_receipts_date
    ON public.fee_receipts (tenant_id, receipt_date DESC);

CREATE INDEX idx_fee_receipts_status
    ON public.fee_receipts (tenant_id, receipt_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_receipts_deleted
    ON public.fee_receipts (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_fee_receipts_updated_at
BEFORE UPDATE ON public.fee_receipts
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.fee_receipts ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 048
-- ============================================
