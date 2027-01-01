
-- ============================================
-- Migration 045: Student Fee Assignment Items
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.student_fee_assignment_items (
    assignment_item_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    student_fee_assignment_id UUID NOT NULL
        REFERENCES public.student_fee_assignments(student_fee_assignment_id)
        ON DELETE RESTRICT,

    fee_structure_item_id UUID NOT NULL
        REFERENCES public.fee_structure_items(fee_structure_item_id)
        ON DELETE RESTRICT,

    fee_category_id UUID NOT NULL
        REFERENCES public.fee_categories(fee_category_id)
        ON DELETE RESTRICT,

    item_name VARCHAR(150) NOT NULL,

    fee_amount NUMERIC(12,2) NOT NULL DEFAULT 0,

    is_optional BOOLEAN NOT NULL DEFAULT FALSE,
    is_selected BOOLEAN NOT NULL DEFAULT TRUE,

    description TEXT,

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

    CONSTRAINT uq_assignment_fee_structure_item
        UNIQUE (
            student_fee_assignment_id,
            fee_structure_item_id
        ),

    CONSTRAINT chk_assignment_item_name
        CHECK (BTRIM(item_name) <> ''),

    CONSTRAINT chk_assignment_item_fee_amount
        CHECK (fee_amount >= 0),

    CONSTRAINT chk_assignment_item_optional_selection
        CHECK (
            is_optional = TRUE
            OR is_selected = TRUE
        ),

    CONSTRAINT chk_assignment_item_deletion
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
-- Validate Fee Assignment Item Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_student_fee_assignment_item()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_assignment_tenant UUID;
    v_assignment_structure UUID;
    v_assignment_deleted BOOLEAN;
    v_assignment_status VARCHAR(20);

    v_structure_tenant UUID;
    v_structure_category UUID;
    v_structure_amount NUMERIC(12,2);
    v_structure_optional BOOLEAN;
    v_structure_deleted BOOLEAN;
    v_structure_status VARCHAR(20);
BEGIN
    SELECT
        tenant_id,
        fee_structure_id,
        is_deleted,
        assignment_status
    INTO
        v_assignment_tenant,
        v_assignment_structure,
        v_assignment_deleted,
        v_assignment_status
    FROM public.student_fee_assignments
    WHERE student_fee_assignment_id =
        NEW.student_fee_assignment_id
    FOR SHARE;

    IF NOT FOUND
        OR v_assignment_deleted
        OR v_assignment_status <> 'active' THEN
        RAISE EXCEPTION
            'Student fee assignment must be active and not deleted';
    END IF;

    SELECT
        tenant_id,
        fee_category_id,
        fee_amount,
        is_optional,
        is_deleted,
        status
    INTO
        v_structure_tenant,
        v_structure_category,
        v_structure_amount,
        v_structure_optional,
        v_structure_deleted,
        v_structure_status
    FROM public.fee_structure_items
    WHERE fee_structure_item_id = NEW.fee_structure_item_id
    FOR SHARE;

    IF NOT FOUND
        OR v_structure_deleted
        OR v_structure_status <> 'active' THEN
        RAISE EXCEPTION
            'Fee structure item must be active and not deleted';
    END IF;

    IF v_assignment_tenant <> NEW.tenant_id
        OR v_structure_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Fee assignment item records must belong to the same school';
    END IF;

    IF v_assignment_structure IS DISTINCT FROM (
        SELECT fee_structure_id
        FROM public.fee_structure_items
        WHERE fee_structure_item_id = NEW.fee_structure_item_id
    ) THEN
        RAISE EXCEPTION
            'Fee structure item does not belong to the assigned fee structure';
    END IF;

    IF NEW.fee_category_id <> v_structure_category THEN
        RAISE EXCEPTION
            'Fee category does not match the fee structure item';
    END IF;

    IF NEW.is_optional <> v_structure_optional THEN
        RAISE EXCEPTION
            'Optional selection must match the fee structure item';
    END IF;

    IF NEW.fee_amount <> v_structure_amount THEN
        RAISE EXCEPTION
            'Assigned fee amount must match the fee structure item amount';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_student_fee_assignment_item
BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_fee_assignment_id,
    fee_structure_item_id,
    fee_category_id,
    fee_amount,
    is_optional
ON public.student_fee_assignment_items
FOR EACH ROW
EXECUTE FUNCTION public.validate_student_fee_assignment_item();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_student_fee_assignment_items_tenant
    ON public.student_fee_assignment_items (tenant_id);

CREATE INDEX idx_student_fee_assignment_items_assignment
    ON public.student_fee_assignment_items (student_fee_assignment_id);

CREATE INDEX idx_student_fee_assignment_items_structure_item
    ON public.student_fee_assignment_items (fee_structure_item_id);

CREATE INDEX idx_student_fee_assignment_items_category
    ON public.student_fee_assignment_items (fee_category_id);

CREATE INDEX idx_student_fee_assignment_items_deleted
    ON public.student_fee_assignment_items (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_student_fee_assignment_items_updated_at
BEFORE UPDATE ON public.student_fee_assignment_items
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.student_fee_assignment_items
ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 045
-- ============================================
