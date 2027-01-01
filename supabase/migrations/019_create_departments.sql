
-- ============================================
-- Migration 019: Create Departments Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.departments (
    department_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    department_code VARCHAR(50) NOT NULL,
    department_name VARCHAR(150) NOT NULL,

    description TEXT,

    department_type VARCHAR(30) NOT NULL DEFAULT 'academic'
        CHECK (
            department_type IN (
                'academic',
                'administrative',
                'support',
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

    CONSTRAINT uq_departments_tenant_code
        UNIQUE (tenant_id, department_code),

    CONSTRAINT chk_departments_code
        CHECK (
            btrim(department_code) <> ''
            AND department_code = btrim(department_code)
        ),

    CONSTRAINT chk_departments_name
        CHECK (btrim(department_name) <> ''),

    CONSTRAINT chk_departments_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_departments_deletion_status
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

CREATE INDEX idx_departments_tenant_id
    ON public.departments (tenant_id);

CREATE INDEX idx_departments_name
    ON public.departments (tenant_id, department_name);

CREATE INDEX idx_departments_type
    ON public.departments (tenant_id, department_type);

CREATE INDEX idx_departments_display_order
    ON public.departments (tenant_id, display_order);

CREATE INDEX idx_departments_status
    ON public.departments (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_departments_deleted
    ON public.departments (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_departments_updated_at
BEFORE UPDATE ON public.departments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.departments ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 019
-- ============================================
