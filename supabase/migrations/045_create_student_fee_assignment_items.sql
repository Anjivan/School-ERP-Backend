CREATE TABLE student_fee_assignment_items (
    assignment_item_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    student_fee_assignment_id UUID NOT NULL
        REFERENCES student_fee_assignments(assignment_id),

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

    CONSTRAINT chk_assignment_item_fee_amount
        CHECK (fee_amount >= 0),

    CONSTRAINT chk_assignment_item_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        ),

    CONSTRAINT uq_assignment_fee_structure_item
        UNIQUE (student_fee_assignment_id, fee_structure_item_id)
);

CREATE INDEX idx_student_fee_assignment_items_tenant
    ON student_fee_assignment_items(tenant_id);

CREATE INDEX idx_student_fee_assignment_items_assignment
    ON student_fee_assignment_items(student_fee_assignment_id);

CREATE INDEX idx_student_fee_assignment_items_category
    ON student_fee_assignment_items(fee_category_id);