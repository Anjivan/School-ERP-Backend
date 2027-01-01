
CREATE TABLE public.fee_payment_allocations (
    allocation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    payment_id UUID NOT NULL
        REFERENCES public.fee_payments(payment_id)
        ON DELETE RESTRICT,

    fee_installment_id UUID NOT NULL
        REFERENCES public.fee_installments(fee_installment_id)
        ON DELETE RESTRICT,

    allocated_amount NUMERIC(12,2) NOT NULL
        CHECK (allocated_amount > 0),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_fee_allocation_deletion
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

CREATE OR REPLACE FUNCTION public.validate_fee_payment_allocation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_payment_tenant UUID;
    v_payment_assignment UUID;
    v_payment_amount NUMERIC(12,2);
    v_payment_status VARCHAR(20);
    v_payment_deleted BOOLEAN;

    v_installment_tenant UUID;
    v_installment_assignment UUID;
    v_installment_amount NUMERIC(12,2);
    v_installment_deleted BOOLEAN;

    v_payment_allocated NUMERIC(12,2);
    v_installment_allocated NUMERIC(12,2);
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Fee payment allocations cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.payment_id IS DISTINCT FROM OLD.payment_id
           OR NEW.fee_installment_id IS DISTINCT FROM OLD.fee_installment_id
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Allocation tenant, payment, installment and creation time are immutable';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Use the authorized restore workflow to restore an allocation';
        END IF;
    END IF;

    -- Lock payment so concurrent allocations cannot exceed its amount.
    SELECT
        tenant_id,
        student_fee_assignment_id,
        payment_amount,
        payment_status,
        is_deleted
    INTO
        v_payment_tenant,
        v_payment_assignment,
        v_payment_amount,
        v_payment_status,
        v_payment_deleted
    FROM public.fee_payments
    WHERE payment_id = NEW.payment_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid fee payment';
    END IF;

    -- Lock installment so concurrent allocations cannot exceed its amount.
    SELECT
        tenant_id,
        student_fee_assignment_id,
        installment_amount,
        is_deleted
    INTO
        v_installment_tenant,
        v_installment_assignment,
        v_installment_amount,
        v_installment_deleted
    FROM public.fee_installments
    WHERE fee_installment_id = NEW.fee_installment_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invalid fee installment';
    END IF;

    -- Validate ownership, including when an allocation is being deleted.
    IF NEW.tenant_id <> v_payment_tenant
       OR NEW.tenant_id <> v_installment_tenant THEN
        RAISE EXCEPTION
            'Payment, installment and allocation must belong to the same school';
    END IF;

    IF v_payment_assignment <> v_installment_assignment THEN
        RAISE EXCEPTION
            'Payment and installment must belong to the same student fee assignment';
    END IF;

    -- Soft deletion releases the allocation capacity.
    -- Do not run capacity checks for a deleted allocation.
    IF NEW.is_deleted = FALSE THEN

        IF v_payment_deleted = TRUE THEN
            RAISE EXCEPTION
                'Cannot allocate a deleted payment';
        END IF;

        IF v_installment_deleted = TRUE THEN
            RAISE EXCEPTION
                'Cannot allocate payment to a deleted installment';
        END IF;

        IF v_payment_status <> 'completed' THEN
            RAISE EXCEPTION
                'Only completed payments can be allocated';
        END IF;

        -- Total active allocations for this payment, excluding this row.
        SELECT COALESCE(SUM(allocated_amount), 0)
        INTO v_payment_allocated
        FROM public.fee_payment_allocations
        WHERE payment_id = NEW.payment_id
          AND is_deleted = FALSE
          AND allocation_id IS DISTINCT FROM NEW.allocation_id;

        IF v_payment_allocated + NEW.allocated_amount > v_payment_amount THEN
            RAISE EXCEPTION
                'Total allocations cannot exceed the payment amount';
        END IF;

        -- Total active allocations for this installment, excluding this row.
        SELECT COALESCE(SUM(allocated_amount), 0)
        INTO v_installment_allocated
        FROM public.fee_payment_allocations
        WHERE fee_installment_id = NEW.fee_installment_id
          AND is_deleted = FALSE
          AND allocation_id IS DISTINCT FROM NEW.allocation_id;

        IF v_installment_allocated + NEW.allocated_amount > v_installment_amount THEN
            RAISE EXCEPTION
                'Total allocations cannot exceed the installment amount';
        END IF;

    ELSE
        IF NEW.deleted_at IS NULL OR NEW.deleted_by IS NULL THEN
            RAISE EXCEPTION
                'Deleted allocations must record deletion time and user';
        END IF;
    END IF;

    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_fee_payment_allocation
BEFORE INSERT OR UPDATE OR DELETE
ON public.fee_payment_allocations
FOR EACH ROW
EXECUTE FUNCTION public.validate_fee_payment_allocation();

CREATE INDEX idx_fee_payment_allocations_tenant
    ON public.fee_payment_allocations(tenant_id);

CREATE INDEX idx_fee_payment_allocations_payment
    ON public.fee_payment_allocations(payment_id)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_payment_allocations_installment
    ON public.fee_payment_allocations(fee_installment_id)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_payment_allocations_deleted
    ON public.fee_payment_allocations(tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

ALTER TABLE public.fee_payment_allocations
ENABLE ROW LEVEL SECURITY;
