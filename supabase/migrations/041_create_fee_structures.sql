-- =====================================================
-- Migration 041: Create Fee Structures
-- =====================================================

CREATE TABLE fee_structures (

    fee_structure_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    academic_year_id UUID NOT NULL
        REFERENCES academic_years(academic_year_id),

    class_id UUID NOT NULL
        REFERENCES classes(class_id),

    structure_code VARCHAR(50) NOT NULL,

    structure_name VARCHAR(150) NOT NULL,

    description TEXT,

    effective_from DATE,

    effective_to DATE,

    structure_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            structure_status IN (
                'draft',
                'active',
                'inactive',
                'archived'
            )
        ),

    created_by UUID
        REFERENCES user_accounts(user_id),

    updated_by UUID
        REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT uq_fee_structure_code
        UNIQUE (tenant_id, academic_year_id, structure_code),

    CONSTRAINT chk_fee_structure_dates
        CHECK (
            effective_to IS NULL
            OR effective_from IS NULL
            OR effective_to >= effective_from
        ),

    CONSTRAINT chk_fee_structure_deletion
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
-- Validate Fee Structure Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_fee_structure()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_year_tenant UUID;
    v_class_tenant UUID;
BEGIN

    SELECT tenant_id
    INTO v_year_tenant
    FROM academic_years
    WHERE academic_year_id = NEW.academic_year_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid or deleted academic year.';
    END IF;


    SELECT tenant_id
    INTO v_class_tenant
    FROM classes
    WHERE class_id = NEW.class_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid or deleted class.';
    END IF;


    IF NEW.tenant_id <> v_year_tenant
       OR NEW.tenant_id <> v_class_tenant THEN

        RAISE EXCEPTION
            'Fee structure, academic year and class must belong to the same school.';

    END IF;


    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_fee_structure

BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    class_id

ON fee_structures

FOR EACH ROW

EXECUTE FUNCTION validate_fee_structure();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_fee_structures_tenant
    ON fee_structures(tenant_id);

CREATE INDEX idx_fee_structures_academic_year
    ON fee_structures(academic_year_id);

CREATE INDEX idx_fee_structures_class
    ON fee_structures(class_id);

CREATE INDEX idx_fee_structures_status
    ON fee_structures(structure_status);

CREATE INDEX idx_fee_structures_deleted
    ON fee_structures(is_deleted);


-- =====================================================
-- End of Migration 041
-- =====================================================