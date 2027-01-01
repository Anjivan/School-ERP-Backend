
-- ============================================
-- Migration 042: Fee Structure Items
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.fee_structure_items (
    fee_structure_item_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    fee_structure_id UUID NOT NULL
        REFERENCES public.fee_structures(fee_structure_id)
        ON DELETE RESTRICT,

    fee_category_id UUID NOT NULL
        REFERENCES public.fee_categories(fee_category_id)
        ON DELETE RESTRICT,

    fee_amount NUMERIC(12,2) NOT NULL,
    is_optional BOOLEAN NOT NULL DEFAULT FALSE,
    description TEXT,

    display_order INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_fee_structure_category
        UNIQUE (fee_structure_id, fee_category_id),

    CONSTRAINT chk_fee_structure_item_amount
        CHECK (fee_amount >= 0),

    CONSTRAINT chk_fee_structure_item_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_fee_structure_item_description
        CHECK (
            description IS NULL
            OR BTRIM(description) <> ''
        ),

    CONSTRAINT chk_fee_structure_item_deletion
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
-- Validate Fee Structure Item Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_fee_structure_item()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_structure_tenant UUID;
    v_structure_deleted BOOLEAN;

    v_category_tenant UUID;
    v_category_deleted BOOLEAN;
    v_category_status VARCHAR(20);
BEGIN
    SELECT tenant_id, is_deleted
    INTO v_structure_tenant, v_structure_deleted
    FROM public.fee_structures
    WHERE fee_structure_id = NEW.fee_structure_id
    FOR SHARE;

    IF NOT FOUND
        OR v_structure_deleted
        OR v_structure_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Invalid or deleted fee structure for this school';
    END IF;

    SELECT tenant_id, is_deleted, status
    INTO v_category_tenant, v_category_deleted, v_category_status
    FROM public.fee_categories
    WHERE fee_category_id = NEW.fee_category_id
    FOR SHARE;

    IF NOT FOUND
        OR v_category_deleted
        OR v_category_status <> 'active'
        OR v_category_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Invalid, inactive or deleted fee category for this school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_fee_structure_item
BEFORE INSERT OR UPDATE OF
    tenant_id,
    fee_structure_id,
    fee_category_id
ON public.fee_structure_items
FOR EACH ROW
EXECUTE FUNCTION public.validate_fee_structure_item();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_fee_structure_items_tenant
    ON public.fee_structure_items (tenant_id);

CREATE INDEX idx_fee_structure_items_structure
    ON public.fee_structure_items (fee_structure_id);

CREATE INDEX idx_fee_structure_items_category
    ON public.fee_structure_items (fee_category_id);

CREATE INDEX idx_fee_structure_items_status
    ON public.fee_structure_items (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_fee_structure_items_deleted
    ON public.fee_structure_items (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_fee_structure_items_updated_at
BEFORE UPDATE ON public.fee_structure_items
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.fee_structure_items ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 042
-- ============================================
