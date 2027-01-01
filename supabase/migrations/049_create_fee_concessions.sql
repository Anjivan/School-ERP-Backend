
-- =====================================================
-- Migration 049: Create Fee Concessions
-- =====================================================

CREATE TABLE fee_concessions (

    concession_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    enrollment_id UUID NOT NULL
        REFERENCES student_enrollments(enrollment_id),

    student_fee_assignment_id UUID
        REFERENCES student_fee_assignments(student_fee_assignment_id),

    fee_category_id UUID
        REFERENCES fee_categories(fee_category_id),

    concession_name VARCHAR(150) NOT NULL,

    concession_type VARCHAR(20) NOT NULL
        CHECK (
            concession_type IN (
                'percentage',
                'fixed_amount'
            )
        ),

    concession_value NUMERIC(12,2) NOT NULL,

    reason TEXT NOT NULL,

    application_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (
            application_status IN (
                'pending',
                'approved',
                'rejected',
                'cancelled'
            )
        ),

    approved_by UUID
        REFERENCES user_accounts(user_id),

    approved_at TIMESTAMPTZ,

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT chk_fee_concession_value
        CHECK (
            (
                concession_type = 'percentage'
                AND concession_value > 0
                AND concession_value <= 100
            )
            OR
            (
                concession_type = 'fixed_amount'
                AND concession_value > 0
            )
        ),

    CONSTRAINT chk_fee_concession_approval
        CHECK (
            (
                application_status = 'approved'
                AND approved_by IS NOT NULL
                AND approved_at IS NOT NULL
            )
            OR
            (
                application_status <> 'approved'
                AND approved_by IS NULL
                AND approved_at IS NULL
            )
        ),

    CONSTRAINT chk_fee_concession_deletion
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
-- Validate Fee Concession Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_fee_concession()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_enrollment_tenant UUID;
    v_enrollment_deleted BOOLEAN;

    v_assignment_tenant UUID;
    v_assignment_enrollment UUID;
    v_assignment_deleted BOOLEAN;

    v_category_tenant UUID;
    v_category_deleted BOOLEAN;
BEGIN

    -- Validate student enrollment
    SELECT tenant_id, is_deleted
    INTO v_enrollment_tenant, v_enrollment_deleted
    FROM student_enrollments
    WHERE enrollment_id = NEW.enrollment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid student enrollment.';
    END IF;

    IF v_enrollment_deleted THEN
        RAISE EXCEPTION
            'Cannot create a concession for a deleted enrollment.';
    END IF;


    -- Validate optional fee assignment
    IF NEW.student_fee_assignment_id IS NOT NULL THEN

        SELECT
            tenant_id,
            enrollment_id,
            is_deleted
        INTO
            v_assignment_tenant,
            v_assignment_enrollment,
            v_assignment_deleted
        FROM student_fee_assignments
        WHERE student_fee_assignment_id =
              NEW.student_fee_assignment_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Invalid student fee assignment.';
        END IF;

        IF v_assignment_deleted THEN
            RAISE EXCEPTION
                'Cannot apply a concession to a deleted fee assignment.';
        END IF;

        IF v_assignment_tenant <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Fee assignment belongs to another school.';
        END IF;

        IF v_assignment_enrollment <> NEW.enrollment_id THEN
            RAISE EXCEPTION
                'Fee assignment does not belong to the selected student enrollment.';
        END IF;

    END IF;


    -- Validate optional fee category
    IF NEW.fee_category_id IS NOT NULL THEN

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

        IF v_category_tenant <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Fee category belongs to another school.';
        END IF;

    END IF;


    -- Validate enrollment ownership
    IF v_enrollment_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Student enrollment belongs to another school.';
    END IF;

    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_fee_concession

BEFORE INSERT OR UPDATE OF
    tenant_id,
    enrollment_id,
    student_fee_assignment_id,
    fee_category_id

ON fee_concessions

FOR EACH ROW

EXECUTE FUNCTION validate_fee_concession();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_fee_concessions_tenant
    ON fee_concessions(tenant_id);

CREATE INDEX idx_fee_concessions_enrollment
    ON fee_concessions(enrollment_id);

CREATE INDEX idx_fee_concessions_assignment
    ON fee_concessions(student_fee_assignment_id);

CREATE INDEX idx_fee_concessions_category
    ON fee_concessions(fee_category_id);

CREATE INDEX idx_fee_concessions_status
    ON fee_concessions(application_status);

CREATE INDEX idx_fee_concessions_deleted
    ON fee_concessions(is_deleted);


-- =====================================================
-- End of Migration 049
-- =====================================================
