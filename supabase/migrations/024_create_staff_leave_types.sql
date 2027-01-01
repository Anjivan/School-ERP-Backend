
-- ============================================
-- Migration 024: Staff Leave Types
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_leave_types (
    leave_type_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    leave_code VARCHAR(50) NOT NULL,
    leave_name VARCHAR(150) NOT NULL,

    description TEXT,

    is_paid BOOLEAN NOT NULL DEFAULT TRUE,
    requires_document BOOLEAN NOT NULL DEFAULT FALSE,

    annual_quota NUMERIC(6,2),

    allows_carry_forward BOOLEAN NOT NULL DEFAULT FALSE,
    maximum_carry_forward_days NUMERIC(6,2),

    display_order INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    -- Audit information
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_staff_leave_types_tenant_code
        UNIQUE (tenant_id, leave_code),

    CONSTRAINT chk_staff_leave_types_code
        CHECK (
            btrim(leave_code) <> ''
            AND leave_code = btrim(leave_code)
        ),

    CONSTRAINT chk_staff_leave_types_name
        CHECK (btrim(leave_name) <> ''),

    CONSTRAINT chk_staff_leave_types_annual_quota
        CHECK (
            annual_quota IS NULL
            OR annual_quota >= 0
        ),

    CONSTRAINT chk_staff_leave_types_carry_forward
        CHECK (
            (
                allows_carry_forward = FALSE
                AND maximum_carry_forward_days IS NULL
            )
            OR
            (
                allows_carry_forward = TRUE
                AND (
                    maximum_carry_forward_days IS NULL
                    OR maximum_carry_forward_days >= 0
                )
            )
        ),

    CONSTRAINT chk_staff_leave_types_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_staff_leave_types_deletion_status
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
-- Indexes
-- ============================================

CREATE INDEX idx_staff_leave_types_tenant
    ON public.staff_leave_types (tenant_id);

CREATE INDEX idx_staff_leave_types_name
    ON public.staff_leave_types (tenant_id, leave_name);

CREATE INDEX idx_staff_leave_types_status
    ON public.staff_leave_types (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_staff_leave_types_display_order
    ON public.staff_leave_types (tenant_id, display_order);

CREATE INDEX idx_staff_leave_types_deleted
    ON public.staff_leave_types (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_staff_leave_types_updated_at
BEFORE UPDATE ON public.staff_leave_types
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.staff_leave_types ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 024
-- ============================================
