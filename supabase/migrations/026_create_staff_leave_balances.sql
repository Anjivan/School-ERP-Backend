
-- ============================================
-- Migration 026: Staff Leave Balances
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_leave_balances (
    leave_balance_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    staff_id UUID NOT NULL
        REFERENCES public.staff(staff_id)
        ON DELETE RESTRICT,

    leave_type_id UUID NOT NULL
        REFERENCES public.staff_leave_types(leave_type_id)
        ON DELETE RESTRICT,

    academic_year_id UUID NOT NULL
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    opening_balance NUMERIC(7,2) NOT NULL DEFAULT 0,
    annual_entitlement NUMERIC(7,2) NOT NULL DEFAULT 0,
    additional_credits NUMERIC(7,2) NOT NULL DEFAULT 0,
    carry_forward_days NUMERIC(7,2) NOT NULL DEFAULT 0,

    used_days NUMERIC(7,2) NOT NULL DEFAULT 0,
    pending_days NUMERIC(7,2) NOT NULL DEFAULT 0,

    remaining_balance NUMERIC(7,2)
        GENERATED ALWAYS AS (
            opening_balance
            + annual_entitlement
            + additional_credits
            + carry_forward_days
            - used_days
            - pending_days
        ) STORED,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'closed')),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_staff_leave_balance
        UNIQUE (
            tenant_id,
            staff_id,
            leave_type_id,
            academic_year_id
        ),

    CONSTRAINT chk_staff_leave_balance_nonnegative
        CHECK (
            opening_balance >= 0
            AND annual_entitlement >= 0
            AND additional_credits >= 0
            AND carry_forward_days >= 0
            AND used_days >= 0
            AND pending_days >= 0
        ),

    CONSTRAINT chk_staff_leave_balance_available
        CHECK (
            used_days + pending_days
            <= opening_balance
             + annual_entitlement
             + additional_credits
             + carry_forward_days
        ),

    CONSTRAINT chk_staff_leave_balance_deletion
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
-- Tenant and Relationship Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_staff_leave_balance()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant UUID;
    v_deleted BOOLEAN;
    v_status VARCHAR(30);
BEGIN
    -- Lock and validate staff.
    SELECT tenant_id, is_deleted, employment_status
    INTO v_tenant, v_deleted, v_status
    FROM public.staff
    WHERE staff_id = NEW.staff_id
    FOR SHARE;

    IF NOT FOUND
       OR v_tenant <> NEW.tenant_id
       OR v_deleted
       OR v_status <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive staff member for this school';
    END IF;

    -- Lock and validate leave type.
    SELECT tenant_id, is_deleted, status
    INTO v_tenant, v_deleted, v_status
    FROM public.staff_leave_types
    WHERE leave_type_id = NEW.leave_type_id
    FOR SHARE;

    IF NOT FOUND
       OR v_tenant <> NEW.tenant_id
       OR v_deleted
       OR v_status <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive leave type for this school';
    END IF;

    -- Lock and validate academic year.
    SELECT tenant_id, is_deleted
    INTO v_tenant, v_deleted
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id
    FOR SHARE;

    IF NOT FOUND
       OR v_tenant <> NEW.tenant_id
       OR v_deleted THEN
        RAISE EXCEPTION 'Invalid academic year for this school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_staff_leave_balance
BEFORE INSERT OR UPDATE OF
    tenant_id,
    staff_id,
    leave_type_id,
    academic_year_id
ON public.staff_leave_balances
FOR EACH ROW
EXECUTE FUNCTION public.validate_staff_leave_balance();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_staff_leave_balances_tenant
    ON public.staff_leave_balances (tenant_id);

CREATE INDEX idx_staff_leave_balances_staff
    ON public.staff_leave_balances (staff_id);

CREATE INDEX idx_staff_leave_balances_leave_type
    ON public.staff_leave_balances (leave_type_id);

CREATE INDEX idx_staff_leave_balances_academic_year
    ON public.staff_leave_balances (tenant_id, academic_year_id);

CREATE INDEX idx_staff_leave_balances_status
    ON public.staff_leave_balances (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_staff_leave_balances_deleted
    ON public.staff_leave_balances (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_staff_leave_balances_updated_at
BEFORE UPDATE ON public.staff_leave_balances
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.staff_leave_balances
ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 026
-- ============================================
