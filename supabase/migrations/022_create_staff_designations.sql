
-- ============================================
-- Migration 022: Staff Designations
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_designations (
    designation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    designation_code VARCHAR(50) NOT NULL,
    designation_name VARCHAR(150) NOT NULL,

    description TEXT,

    designation_category VARCHAR(30) NOT NULL DEFAULT 'teaching'
        CHECK (
            designation_category IN (
                'teaching',
                'administrative',
                'accounts',
                'support',
                'management',
                'other'
            )
        ),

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

    CONSTRAINT uq_staff_designations_tenant_code
        UNIQUE (tenant_id, designation_code),

    CONSTRAINT chk_staff_designations_code
        CHECK (
            btrim(designation_code) <> ''
            AND designation_code = btrim(designation_code)
        ),

    CONSTRAINT chk_staff_designations_name
        CHECK (btrim(designation_name) <> ''),

    CONSTRAINT chk_staff_designations_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_staff_designations_deletion_status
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

CREATE INDEX idx_staff_designations_tenant
    ON public.staff_designations (tenant_id);

CREATE INDEX idx_staff_designations_name
    ON public.staff_designations (tenant_id, designation_name);

CREATE INDEX idx_staff_designations_category
    ON public.staff_designations (tenant_id, designation_category);

CREATE INDEX idx_staff_designations_status
    ON public.staff_designations (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_staff_designations_display_order
    ON public.staff_designations (tenant_id, display_order);

CREATE INDEX idx_staff_designations_deleted
    ON public.staff_designations (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_staff_designations_updated_at
BEFORE UPDATE ON public.staff_designations
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.staff_designations ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 022
-- ============================================
