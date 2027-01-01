-- =====================================================
-- Migration 042: Create Fee Structure Items
-- =====================================================

CREATE TABLE fee_structure_items (

    fee_structure_item_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    fee_structure_id UUID NOT NULL
        REFERENCES fee_structures(fee_structure_id),

    fee_category_id UUID NOT NULL
        REFERENCES fee_categories(fee_category_id),

    fee_amount NUMERIC(12,2) NOT NULL,

    is_optional BOOLEAN NOT NULL DEFAULT FALSE,

    description TEXT,

    display_order INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'inactive')
        ),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT uq_fee_structure_category
        UNIQUE (fee_structure_id, fee_category_id),

    CONSTRAINT chk_fee_structure_item_amount
        CHECK (fee_amount >= 0),

    CONSTRAINT chk_fee_structure_item_deletion
        CHECK (
            (
                is_deleted = FALSE
                AND deleted_at IS NULL
            )
            OR
            (
                is_deleted = TRUE
                AND deleted_at IS NOT NULL
            )
        )
);


-- =====================================================
-- Validate Fee Structure Item Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_fee_structure_item()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_structure_tenant UUID;
    v_structure_deleted BOOLEAN;

    v_category_tenant UUID;
    v_category_deleted BOOLEAN;
BEGIN

    -- Validate fee structure

    SELECT tenant_id, is_deleted
    INTO v_structure_tenant, v_structure_deleted
    FROM fee_structures
    WHERE fee_structure_id = NEW.fee_structure_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid fee structure.';
    END IF;

    IF v_structure_deleted THEN
        RAISE EXCEPTION
            'Cannot add fee items to a deleted fee structure.';
    END IF;


    -- Validate fee category

    SELECT tenant_id, is_deleted
    INTO v_category_tenant, v_category_deleted
    FROM fee_categories
    WHERE fee_category_id = NEW.fee_category_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid fee category.';
    END IF;

    IF v_category_deleted THEN
        RAISE EXCEPTION
            'Cannot use a deleted fee category.';
    END IF;


    -- Validate school ownership

    IF NEW.tenant_id <> v_structure_tenant
       OR NEW.tenant_id <> v_category_tenant THEN

        RAISE EXCEPTION
            'Fee structure item and fee category must belong to the same school.';

    END IF;

    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_fee_structure_item

BEFORE INSERT OR UPDATE OF
    tenant_id,
    fee_structure_id,
    fee_category_id

ON fee_structure_items

FOR EACH ROW

EXECUTE FUNCTION validate_fee_structure_item();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_fee_structure_items_tenant
    ON fee_structure_items(tenant_id);

CREATE INDEX idx_fee_structure_items_structure
    ON fee_structure_items(fee_structure_id);

CREATE INDEX idx_fee_structure_items_category
    ON fee_structure_items(fee_category_id);

CREATE INDEX idx_fee_structure_items_status
    ON fee_structure_items(status);

CREATE INDEX idx_fee_structure_items_deleted
    ON fee_structure_items(is_deleted);


-- =====================================================
-- End of Migration 042
-- =====================================================