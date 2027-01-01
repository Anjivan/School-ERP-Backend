
-- ============================================
-- Migration 031: Examination Types
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examination_types (
    examination_type_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    examination_type_code VARCHAR(50) NOT NULL,
    examination_type_name VARCHAR(150) NOT NULL,

    description TEXT,

    examination_category VARCHAR(30) NOT NULL DEFAULT 'academic'
        CHECK (
            examination_category IN (
                'academic',
                'practical',
                'oral',
                'project',
                'other'
            )
        ),

    display_order INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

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

    CONSTRAINT uq_examination_types_tenant_code
        UNIQUE (tenant_id, examination_type_code),

    CONSTRAINT chk_examination_types_code
        CHECK (
            btrim(examination_type_code) <> ''
            AND examination_type_code = btrim(examination_type_code)
        ),

    CONSTRAINT chk_examination_types_name
        CHECK (btrim(examination_type_name) <> ''),

    CONSTRAINT chk_examination_types_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_examination_types_deletion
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

CREATE INDEX idx_examination_types_tenant
    ON public.examination_types (tenant_id);

CREATE INDEX idx_examination_types_name
    ON public.examination_types (tenant_id, examination_type_name);

CREATE INDEX idx_examination_types_category
    ON public.examination_types (tenant_id, examination_category);

CREATE INDEX idx_examination_types_status
    ON public.examination_types (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_examination_types_display_order
    ON public.examination_types (tenant_id, display_order);

CREATE INDEX idx_examination_types_deleted
    ON public.examination_types (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_examination_types_updated_at
BEFORE UPDATE ON public.examination_types
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.examination_types ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 031
-- ============================================
