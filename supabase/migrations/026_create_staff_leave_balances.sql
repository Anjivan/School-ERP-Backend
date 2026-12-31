
-- ============================================
-- Migration 026: Create Staff Leave Balances
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_leave_balances (

    -- Primary identification
    leave_balance_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_staff_leave_balances_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Staff relationship
    staff_id UUID NOT NULL,

    CONSTRAINT fk_staff_leave_balances_staff
        FOREIGN KEY (staff_id)
        REFERENCES public.staff(staff_id)
        ON DELETE RESTRICT,

    -- Leave type relationship
    leave_type_id UUID NOT NULL,

    CONSTRAINT fk_staff_leave_balances_leave_type
        FOREIGN KEY (leave_type_id)
        REFERENCES public.staff_leave_types(leave_type_id)
        ON DELETE RESTRICT,

    -- Academic year relationship
    academic_year_id UUID NOT NULL,

    CONSTRAINT fk_staff_leave_balances_academic_year
        FOREIGN KEY (academic_year_id)
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    -- Leave balance information
    opening_balance NUMERIC(7,2) NOT NULL DEFAULT 0,
    annual_entitlement NUMERIC(7,2) NOT NULL DEFAULT 0,
    additional_credits NUMERIC(7,2) NOT NULL DEFAULT 0,
    carry_forward_days NUMERIC(7,2) NOT NULL DEFAULT 0,

    -- Leave usage
    used_days NUMERIC(7,2) NOT NULL DEFAULT 0,
    pending_days NUMERIC(7,2) NOT NULL DEFAULT 0,

    -- Remaining balance
    remaining_balance NUMERIC(7,2)
        GENERATED ALWAYS AS (
            opening_balance
            + annual_entitlement
            + additional_credits
            + carry_forward_days
            - used_days
        ) STORED,

    -- Balance status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'closed')
        ),

    -- Additional remarks
    remarks TEXT,

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- One balance record per staff, leave type and academic year
    CONSTRAINT uq_staff_leave_balance
        UNIQUE (
            tenant_id,
            staff_id,
            leave_type_id,
            academic_year_id
        ),

    -- Prevent negative balance inputs
    CONSTRAINT chk_staff_leave_balance_nonnegative
        CHECK (
            opening_balance >= 0
            AND annual_entitlement >= 0
            AND additional_credits >= 0
            AND carry_forward_days >= 0
            AND used_days >= 0
            AND pending_days >= 0
        ),

    -- Deletion consistency
    CONSTRAINT chk_staff_leave_balances_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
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
    staff_tenant_id UUID;
    staff_deleted BOOLEAN;

    leave_type_tenant_id UUID;
    leave_type_deleted BOOLEAN;

    academic_tenant_id UUID;
    academic_deleted BOOLEAN;
BEGIN

    -- Validate staff ownership
    SELECT tenant_id, is_deleted
    INTO staff_tenant_id, staff_deleted
    FROM public.staff
    WHERE staff_id = NEW.staff_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Staff record does not exist';
    END IF;

    IF staff_tenant_id <> NEW.tenant_id
        OR staff_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid staff record for this school';
    END IF;

    -- Validate leave type ownership
    SELECT tenant_id, is_deleted
    INTO leave_type_tenant_id, leave_type_deleted
    FROM public.staff_leave_types
    WHERE leave_type_id = NEW.leave_type_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Leave type does not exist';
    END IF;

    IF leave_type_tenant_id <> NEW.tenant_id
        OR leave_type_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid leave type for this school';
    END IF;

    -- Validate academic year ownership
    SELECT tenant_id, is_deleted
    INTO academic_tenant_id, academic_deleted
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Academic year does not exist';
    END IF;

    IF academic_tenant_id <> NEW.tenant_id
        OR academic_deleted = TRUE THEN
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

CREATE INDEX idx_staff_leave_balances_tenant_id
ON public.staff_leave_balances (tenant_id);

CREATE INDEX idx_staff_leave_balances_staff_id
ON public.staff_leave_balances (staff_id);

CREATE INDEX idx_staff_leave_balances_leave_type
ON public.staff_leave_balances (leave_type_id);

CREATE INDEX idx_staff_leave_balances_academic_year
ON public.staff_leave_balances (tenant_id, academic_year_id);

CREATE INDEX idx_staff_leave_balances_status
ON public.staff_leave_balances (tenant_id, status);

CREATE INDEX idx_staff_leave_balances_deleted
ON public.staff_leave_balances (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 026
-- ============================================
