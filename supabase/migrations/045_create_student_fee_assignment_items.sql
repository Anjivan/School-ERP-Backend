
-- =====================================================
-- Migration 045: Create Student Fee Assignment Items
-- =====================================================

CREATE TABLE student_fee_assignment_items (

    assignment_item_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    student_fee_assignment_id UUID NOT NULL
        REFERENCES student_fee_assignments(student_fee_assignment_id),

    fee_structure_item_id UUID NOT NULL
        REFERENCES fee_structure_items(fee_structure_item_id),

    fee_category_id UUID NOT NULL
        REFERENCES fee_categories(fee_category_id),

    item_name VARCHAR(150) NOT NULL,

    fee_amount NUMERIC(12,2) NOT NULL DEFAULT 0,

    is_optional BOOLEAN NOT NULL DEFAULT FALSE,

    is_selected BOOLEAN NOT NULL DEFAULT TRUE,

    description TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT chk_assignment_item_fee_amount
        CHECK (fee_amount >= 0),

    CONSTRAINT chk_assignment_item_deletion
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
        ),

    CONSTRAINT uq_assignment_fee_structure_item
        UNIQUE (
            student_fee_assignment_id,
            fee_structure_item_id
        )
);


-- =====================================================
-- Validate Fee Assignment Item Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_student_fee_assignment_item()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_assignment_tenant UUID;
    v_assignment_deleted BOOLEAN;

    v_structure_tenant UUID;
    v_structure_deleted BOOLEAN;

    v_category_tenant UUID;
    v_category_deleted BOOLEAN;
BEGIN

    -- Validate student fee assignment
    SELECT tenant_id, is_deleted
    INTO v_assignment_tenant, v_assignment_deleted
    FROM student_fee_assignments
    WHERE student_fee_assignment_id =
          NEW.student_fee_assignment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid student fee assignment.';
    END IF;

    IF v_assignment_deleted THEN
        RAISE EXCEPTION
            'Cannot add items to a deleted fee assignment.';
    END IF;


    -- Validate fee structure item
    SELECT tenant_id, is_deleted
    INTO v_structure_tenant, v_structure_deleted
    FROM fee_structure_items
    WHERE fee_structure_item_id =
          NEW.fee_structure_item_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid fee structure item.';
    END IF;

    IF v_structure_deleted THEN
        RAISE EXCEPTION
            'Cannot use a deleted fee structure item.';
    END IF;


    -- Validate fee category
    SELECT tenant_id, is_deleted
    INTO v_category_tenant, v_category_deleted
    FROM fee_categories
    WHERE fee_category_id =
          NEW.fee_category_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid fee category.';
    END IF;

    IF v_category_deleted THEN
        RAISE EXCEPTION
            'Cannot use a deleted fee category.';
    END IF;


    -- Validate tenant ownership
    IF NEW.tenant_id <> v_assignment_tenant
       OR NEW.tenant_id <> v_structure_tenant
       OR NEW.tenant_id <> v_category_tenant THEN

        RAISE EXCEPTION
            'All fee assignment item records must belong to the same school.';

    END IF;

    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_student_fee_assignment_item

BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_fee_assignment_id,
    fee_structure_item_id,
    fee_category_id

ON student_fee_assignment_items

FOR EACH ROW

EXECUTE FUNCTION validate_student_fee_assignment_item();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_student_fee_assignment_items_tenant
    ON student_fee_assignment_items(tenant_id);

CREATE INDEX idx_student_fee_assignment_items_assignment
    ON student_fee_assignment_items(student_fee_assignment_id);

CREATE INDEX idx_student_fee_assignment_items_structure_item
    ON student_fee_assignment_items(fee_structure_item_id);

CREATE INDEX idx_student_fee_assignment_items_category
    ON student_fee_assignment_items(fee_category_id);

CREATE INDEX idx_student_fee_assignment_items_deleted
    ON student_fee_assignment_items(is_deleted);


-- =====================================================
-- End of Migration 045
-- =====================================================
