
-- ============================================
-- Migration 010: Create Classes Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.classes (
    class_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    class_code VARCHAR(50) NOT NULL,
    class_name VARCHAR(100) NOT NULL,
    description TEXT,

    display_order INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'active',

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

    CONSTRAINT chk_classes_code_not_empty
        CHECK (btrim(class_code) <> ''),

    CONSTRAINT chk_classes_name_not_empty
        CHECK (btrim(class_name) <> ''),

    CONSTRAINT chk_classes_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_classes_status
        CHECK (status IN ('active', 'inactive')),

    CONSTRAINT chk_classes_deletion_status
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
        ),

    -- Keep class codes unique, including deleted records.
    -- Restore existing classes instead of duplicating them.
    CONSTRAINT uq_classes_tenant_code
        UNIQUE (tenant_id, class_code)
);

-- Tenant lookup
CREATE INDEX idx_classes_tenant_id
    ON public.classes (tenant_id);

-- Class ordering
CREATE INDEX idx_classes_display_order
    ON public.classes (tenant_id, display_order);

-- Active class lookup
CREATE INDEX idx_classes_status
    ON public.classes (tenant_id, status)
    WHERE is_deleted = FALSE;

-- Recycle Bin lookup
CREATE INDEX idx_classes_deleted
    ON public.classes (deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_classes_updated_at
BEFORE UPDATE ON public.classes
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.classes ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 010
-- ============================================
