-- =====================================================
-- Migration 043: Create Student Fee Assignments
-- =====================================================

CREATE TABLE student_fee_assignments (

    student_fee_assignment_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    enrollment_id UUID NOT NULL
        REFERENCES student_enrollments(enrollment_id),

    fee_structure_id UUID NOT NULL
        REFERENCES fee_structures(fee_structure_id),

    assigned_date DATE NOT NULL DEFAULT CURRENT_DATE,

    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            assignment_status IN (
                'active',
                'inactive',
                'cancelled'
            )
        ),

    remarks TEXT,

    assigned_by UUID
        REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT uq_student_fee_assignment
        UNIQUE (enrollment_id, fee_structure_id),

    CONSTRAINT chk_student_fee_assignment_deletion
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
-- Validate Student Fee Assignment Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_student_fee_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_enrollment_tenant UUID;
    v_enrollment_class UUID;
    v_enrollment_year UUID;
    v_enrollment_deleted BOOLEAN;

    v_structure_tenant UUID;
    v_structure_class UUID;
    v_structure_year UUID;
    v_structure_deleted BOOLEAN;
BEGIN

    -- Validate student enrollment

    SELECT
        tenant_id,
        class_id,
        academic_year_id,
        is_deleted
    INTO
        v_enrollment_tenant,
        v_enrollment_class,
        v_enrollment_year,
        v_enrollment_deleted
    FROM student_enrollments
    WHERE enrollment_id = NEW.enrollment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid student enrollment.';
    END IF;

    IF v_enrollment_deleted THEN
        RAISE EXCEPTION
            'Cannot assign fees to a deleted enrollment.';
    END IF;


    -- Validate fee structure

    SELECT
        tenant_id,
        class_id,
        academic_year_id,
        is_deleted
    INTO
        v_structure_tenant,
        v_structure_class,
        v_structure_year,
        v_structure_deleted
    FROM fee_structures
    WHERE fee_structure_id = NEW.fee_structure_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid fee structure.';
    END IF;

    IF v_structure_deleted THEN
        RAISE EXCEPTION
            'Cannot assign a deleted fee structure.';
    END IF;


    -- Validate school ownership

    IF NEW.tenant_id <> v_enrollment_tenant
       OR NEW.tenant_id <> v_structure_tenant THEN

        RAISE EXCEPTION
            'Student fee assignment records must belong to the same school.';

    END IF;


    -- Validate class and academic year

    IF v_enrollment_class <> v_structure_class
       OR v_enrollment_year <> v_structure_year THEN

        RAISE EXCEPTION
            'Fee structure does not match the student enrollment class and academic year.';

    END IF;


    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_student_fee_assignment

BEFORE INSERT OR UPDATE OF
    tenant_id,
    enrollment_id,
    fee_structure_id

ON student_fee_assignments

FOR EACH ROW

EXECUTE FUNCTION validate_student_fee_assignment();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_student_fee_assignments_tenant
    ON student_fee_assignments(tenant_id);

CREATE INDEX idx_student_fee_assignments_enrollment
    ON student_fee_assignments(enrollment_id);

CREATE INDEX idx_student_fee_assignments_structure
    ON student_fee_assignments(fee_structure_id);

CREATE INDEX idx_student_fee_assignments_status
    ON student_fee_assignments(assignment_status);

CREATE INDEX idx_student_fee_assignments_deleted
    ON student_fee_assignments(is_deleted);


-- =====================================================
-- End of Migration 043
-- =====================================================