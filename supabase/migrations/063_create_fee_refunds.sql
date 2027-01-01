
CREATE TABLE public.fee_refunds (
    refund_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    payment_id UUID NOT NULL
        REFERENCES public.fee_payments(payment_id)
        ON DELETE RESTRICT,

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
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    reviewed_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    reviewed_at TIMESTAMPTZ,
    processed_at TIMESTAMPTZ,
    transaction_reference VARCHAR(150),
    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_fee_refund_amount
        CHECK (refund_amount > 0),

    CONSTRAINT uq_fee_refund_reference
        UNIQUE (tenant_id, refund_reference),

    CONSTRAINT chk_fee_refund_reason
        CHECK (length(trim(refund_reason)) > 0),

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

CREATE OR REPLACE FUNCTION public.validate_fee_refund()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_payment_tenant_id UUID;
    v_payment_amount NUMERIC(12,2);
    v_payment_status VARCHAR(20);
    v_existing_refunds NUMERIC(12,2);
    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Fee refund records cannot be permanently deleted';
    END IF;

    SELECT tenant_id, payment_amount, payment_status
    INTO v_payment_tenant_id, v_payment_amount, v_payment_status
    FROM public.fee_payments
    WHERE payment_id = NEW.payment_id
      AND is_deleted = FALSE
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Fee payment does not exist or has been deleted';
    END IF;

    IF v_payment_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Refund and payment must belong to the same school';
    END IF;

    IF v_payment_status NOT IN ('completed', 'refunded') THEN
        RAISE EXCEPTION
            'Only completed payments can be refunded';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.payment_id IS DISTINCT FROM OLD.payment_id
           OR NEW.refund_reference IS DISTINCT FROM OLD.refund_reference
           OR NEW.refund_amount IS DISTINCT FROM OLD.refund_amount
           OR NEW.refund_method IS DISTINCT FROM OLD.refund_method
           OR NEW.requested_by IS DISTINCT FROM OLD.requested_by
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Refund identity, ownership and amount cannot be changed';
        END IF;

        IF OLD.refund_status = 'completed' THEN
            RAISE EXCEPTION
                'Completed refunds cannot be modified';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Restore deleted refunds through an authorized restore workflow';
        END IF;

        IF NEW.refund_status IS DISTINCT FROM OLD.refund_status THEN
            IF NOT (
                (OLD.refund_status = 'pending'
                    AND NEW.refund_status IN ('approved', 'rejected', 'cancelled'))
                OR
                (OLD.refund_status = 'approved'
                    AND NEW.refund_status IN ('processing', 'cancelled'))
                OR
                (OLD.refund_status = 'processing'
                    AND NEW.refund_status = 'completed')
            ) THEN
                RAISE EXCEPTION
                    'Invalid fee refund status transition: % to %',
                    OLD.refund_status,
                    NEW.refund_status;
            END IF;
        END IF;
    END IF;

    -- Validate requester membership.
    IF NEW.requested_by IS NOT NULL THEN
        SELECT membership_status, is_deleted
        INTO v_membership_status, v_membership_deleted
        FROM public.school_memberships
        WHERE tenant_id = NEW.tenant_id
          AND user_id = NEW.requested_by;

        IF NOT FOUND
           OR v_membership_status <> 'active'
           OR v_membership_deleted IS TRUE THEN
            RAISE EXCEPTION
                'Refund requester must have active school membership';
        END IF;
    END IF;

    -- Validate reviewer membership.
    IF NEW.reviewed_by IS NOT NULL THEN
        SELECT membership_status, is_deleted
        INTO v_membership_status, v_membership_deleted
        FROM public.school_memberships
        WHERE tenant_id = NEW.tenant_id
          AND user_id = NEW.reviewed_by;

        IF NOT FOUND
           OR v_membership_status <> 'active'
           OR v_membership_deleted IS TRUE THEN
            RAISE EXCEPTION
                'Refund reviewer must have active school membership';
        END IF;

        IF NEW.reviewed_at IS NULL THEN
            NEW.reviewed_at := NOW();
        END IF;
    END IF;

    -- Validate deleting user membership.
    IF NEW.deleted_by IS NOT NULL THEN
        SELECT membership_status, is_deleted
        INTO v_membership_status, v_membership_deleted
        FROM public.school_memberships
        WHERE tenant_id = NEW.tenant_id
          AND user_id = NEW.deleted_by;

        IF NOT FOUND
           OR v_membership_status <> 'active'
           OR v_membership_deleted IS TRUE THEN
            RAISE EXCEPTION
                'Refund deleting user must have active school membership';
        END IF;
    END IF;

    -- Approved, processing and completed refunds always reserve capacity.
    -- Soft deletion does not erase financial history.
    IF NEW.refund_status IN ('approved', 'processing', 'completed') THEN

        SELECT COALESCE(SUM(refund_amount), 0)
        INTO v_existing_refunds
        FROM public.fee_refunds
        WHERE payment_id = NEW.payment_id
          AND refund_status IN ('approved', 'processing', 'completed')
          AND (
              TG_OP = 'INSERT'
              OR refund_id <> NEW.refund_id
          );

        IF v_existing_refunds + NEW.refund_amount > v_payment_amount THEN
            RAISE EXCEPTION
                'Total approved and completed refunds cannot exceed original payment amount';
        END IF;
    END IF;

    IF NEW.refund_status = 'completed'
       AND NEW.processed_at IS NULL THEN
        NEW.processed_at := NOW();
    END IF;

    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_fee_refund
BEFORE INSERT OR UPDATE OR DELETE
ON public.fee_refunds
FOR EACH ROW
EXECUTE FUNCTION public.validate_fee_refund();

CREATE INDEX idx_fee_refunds_tenant
    ON public.fee_refunds(tenant_id);

CREATE INDEX idx_fee_refunds_payment
    ON public.fee_refunds(payment_id);

CREATE INDEX idx_fee_refunds_status
    ON public.fee_refunds(tenant_id, refund_status);

CREATE INDEX idx_fee_refunds_created_at
    ON public.fee_refunds(tenant_id, created_at DESC);

CREATE INDEX idx_fee_refunds_active_payment
    ON public.fee_refunds(payment_id, refund_status)
    WHERE is_deleted = FALSE;

ALTER TABLE public.fee_refunds
ENABLE ROW LEVEL SECURITY;
