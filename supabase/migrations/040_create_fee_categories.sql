
-- ============================================
-- Migration 040: Fee Categories
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.fee_categories (
    fee_category_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    category_code VARCHAR(50) NOT NULL,
    category_name VARCHAR(150) NOT NULL,

    description TEXT,

    category_type VARCHAR(30) NOT NULL DEFAULT 'other'
        CHECK (
            category_type IN (
                'admission',
                'tuition',
                'examination',
                'transport',
                'hostel',
                'library',
                'other'
            )
        ),

    is_recurring BOOLEAN NOT NULL DEFAULT FALSE,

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

    CONSTRAINT uq_fee_category_code
        UNIQUE (tenant_id, category_code),

    CONSTRAINT chk_fee_category_code
        CHECK (
            category_code = UPPER(BTRIM(category_code))
            AND BTRIM(category_code) <> ''
        ),

    CONSTRAINT chk_fee_category_name
        CHECK (BTRIM(category_name) <> ''),

    CONSTRAINT chk_fee_category_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_fee_category_deletion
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

CREATE INDEX idx_fee_categories_tenant
    ON public.fee_categories (tenant_id);

CREATE INDEX idx_fee_categories_type
    ON public.fee_categories (tenant_id, category_type);

CREATE INDEX idx_fee_categories_status
    ON public.fee_categories (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_categories_deleted
    ON public.fee_categories (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_fee_categories_updated_at
BEFORE UPDATE ON public.fee_categories
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.fee_categories ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 040
-- ============================================
