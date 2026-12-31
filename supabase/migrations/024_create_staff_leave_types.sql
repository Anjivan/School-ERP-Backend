
-- ============================================
-- Migration 024: Create Staff Leave Types Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_leave_types (

    -- Primary identification
    leave_type_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_staff_leave_types_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Leave type identification
    leave_code VARCHAR(50) NOT NULL,
    leave_name VARCHAR(150) NOT NULL,

    -- Leave information
    description TEXT,

    -- Paid or unpaid leave
    is_paid BOOLEAN NOT NULL DEFAULT TRUE,

    -- Whether supporting documents are required
    requires_document BOOLEAN NOT NULL DEFAULT FALSE,

    -- Maximum days allowed per year
    annual_quota NUMERIC(6,2),

    -- Whether unused leave can be carried forward
    allows_carry_forward BOOLEAN NOT NULL DEFAULT FALSE,

    -- Maximum carry-forward days
    maximum_carry_forward_days NUMERIC(6,2),

    -- Display ordering
    display_order INTEGER NOT NULL DEFAULT 0,

    -- Leave type status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'inactive')
        ),

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Unique leave code within a school
    CONSTRAINT uq_staff_leave_types_tenant_code
        UNIQUE (tenant_id, leave_code),

    -- Annual quota validation
    CONSTRAINT chk_staff_leave_types_annual_quota
        CHECK (
            annual_quota IS NULL
            OR annual_quota >= 0
        ),

    -- Carry-forward validation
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

    -- Deletion consistency
    CONSTRAINT chk_staff_leave_types_deletion_status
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
-- Indexes
-- ============================================

CREATE INDEX idx_staff_leave_types_tenant_id
ON public.staff_leave_types (tenant_id);

CREATE INDEX idx_staff_leave_types_name
ON public.staff_leave_types (tenant_id, leave_name);

CREATE INDEX idx_staff_leave_types_status
ON public.staff_leave_types (tenant_id, status);

CREATE INDEX idx_staff_leave_types_display_order
ON public.staff_leave_types (tenant_id, display_order);

CREATE INDEX idx_staff_leave_types_deleted
ON public.staff_leave_types (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 024
-- ============================================
