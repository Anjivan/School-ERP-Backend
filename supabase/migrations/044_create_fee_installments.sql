-- =====================================================
-- Migration 044: Create Fee Installments
-- =====================================================

CREATE TABLE fee_installments (

    fee_installment_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    student_fee_assignment_id UUID NOT NULL
        REFERENCES student_fee_assignments(student_fee_assignment_id),

    installment_number INTEGER NOT NULL,

    installment_name VARCHAR(100) NOT NULL,

    installment_amount NUMERIC(12,2) NOT NULL,

    due_date DATE NOT NULL,

    installment_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (
            installment_status IN (
                'pending',
                'partially_paid',
                'paid',
                'overdue',
                'cancelled'
            )
        ),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT uq_fee_installment_number
        UNIQUE (
            student_fee_assignment_id,
            installment_number
        ),

    CONSTRAINT chk_fee_installment_number
        CHECK (installment_number > 0),

    CONSTRAINT chk_fee_installment_amount
        CHECK (installment_amount >= 0),

    CONSTRAINT chk_fee_installment_deletion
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
-- Validate Fee Installment Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_fee_installment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_assignment_tenant UUID;
    v_assignment_deleted BOOLEAN;
BEGIN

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
            'Cannot create installments for a deleted fee assignment.';
    END IF;

    IF NEW.tenant_id <> v_assignment_tenant THEN
        RAISE EXCEPTION
            'Fee installment and student fee assignment must belong to the same school.';
    END IF;

    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_fee_installment

BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_fee_assignment_id

ON fee_installments

FOR EACH ROW

EXECUTE FUNCTION validate_fee_installment();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_fee_installments_tenant
    ON fee_installments(tenant_id);

CREATE INDEX idx_fee_installments_assignment
    ON fee_installments(student_fee_assignment_id);

CREATE INDEX idx_fee_installments_due_date
    ON fee_installments(due_date);

CREATE INDEX idx_fee_installments_status
    ON fee_installments(installment_status);

CREATE INDEX idx_fee_installments_deleted
    ON fee_installments(is_deleted);


-- =====================================================
-- End of Migration 044
-- =====================================================