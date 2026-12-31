-- =====================================================
-- Migration 036: Create Examination Grades
-- =====================================================

CREATE TABLE examination_grades (

    examination_grade_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    examination_id UUID NOT NULL
        REFERENCES examinations(examination_id),

    grade_code VARCHAR(20) NOT NULL,

    grade_name VARCHAR(100) NOT NULL,

    minimum_percentage NUMERIC(5,2) NOT NULL,

    maximum_percentage NUMERIC(5,2) NOT NULL,

    grade_point NUMERIC(5,2),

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

    CONSTRAINT uq_examination_grade_code
        UNIQUE (examination_id, grade_code),

    CONSTRAINT chk_examination_grade_percentage
        CHECK (
            minimum_percentage >= 0
            AND maximum_percentage <= 100
            AND minimum_percentage <= maximum_percentage
        ),

    CONSTRAINT chk_examination_grade_point
        CHECK (
            grade_point IS NULL OR grade_point >= 0
        ),

    CONSTRAINT chk_examination_grade_deletion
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
-- Validate Examination Grade Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_examination_grade()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_exam_tenant UUID;
    v_exam_deleted BOOLEAN;
BEGIN

    SELECT tenant_id, is_deleted
    INTO v_exam_tenant, v_exam_deleted
    FROM examinations
    WHERE examination_id = NEW.examination_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Invalid examination.';
    END IF;

    IF v_exam_deleted = TRUE THEN
        RAISE EXCEPTION
            'Cannot configure grades for a deleted examination.';
    END IF;

    IF NEW.tenant_id <> v_exam_tenant THEN
        RAISE EXCEPTION
            'Examination grade and examination must belong to the same school.';
    END IF;

    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_examination_grade

BEFORE INSERT OR UPDATE OF
    tenant_id,
    examination_id

ON examination_grades

FOR EACH ROW

EXECUTE FUNCTION validate_examination_grade();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_examination_grades_tenant
    ON examination_grades(tenant_id);

CREATE INDEX idx_examination_grades_examination
    ON examination_grades(examination_id);

CREATE INDEX idx_examination_grades_status
    ON examination_grades(status);

CREATE INDEX idx_examination_grades_deleted
    ON examination_grades(is_deleted);


-- =====================================================
-- End of Migration 036
-- =====================================================