-- =====================================================
-- Migration 039: Create School Notices
-- =====================================================

CREATE TABLE school_notices (

    notice_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    academic_year_id UUID
        REFERENCES academic_years(academic_year_id),

    notice_title VARCHAR(200) NOT NULL,

    notice_description TEXT NOT NULL,

    notice_scope VARCHAR(20) NOT NULL DEFAULT 'school'
        CHECK (
            notice_scope IN ('school', 'class', 'section')
        ),

    class_id UUID
        REFERENCES classes(class_id),

    section_id UUID
        REFERENCES sections(section_id),

    publication_date DATE NOT NULL DEFAULT CURRENT_DATE,

    expiry_date DATE,

    publication_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            publication_status IN (
                'draft',
                'published',
                'cancelled'
            )
        ),

    published_at TIMESTAMPTZ,

    created_by UUID NOT NULL
        REFERENCES user_accounts(user_id),

    updated_by UUID
        REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT chk_notice_scope
        CHECK (
            (
                notice_scope = 'school'
                AND class_id IS NULL
                AND section_id IS NULL
            )
            OR
            (
                notice_scope = 'class'
                AND class_id IS NOT NULL
                AND section_id IS NULL
            )
            OR
            (
                notice_scope = 'section'
                AND class_id IS NOT NULL
                AND section_id IS NOT NULL
            )
        ),

    CONSTRAINT chk_notice_expiry_date
        CHECK (
            expiry_date IS NULL
            OR expiry_date >= publication_date
        ),

    CONSTRAINT chk_notice_publication
        CHECK (
            (
                publication_status = 'published'
                AND published_at IS NOT NULL
            )
            OR
            (
                publication_status <> 'published'
                AND published_at IS NULL
            )
        ),

    CONSTRAINT chk_notice_deletion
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
-- Validate School Notice Relationships
-- =====================================================

CREATE OR REPLACE FUNCTION validate_school_notice()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_year_tenant UUID;
    v_class_tenant UUID;
    v_section_tenant UUID;
    v_section_class UUID;
    v_section_year UUID;
BEGIN

    -- Validate academic year when provided

    IF NEW.academic_year_id IS NOT NULL THEN

        SELECT tenant_id
        INTO v_year_tenant
        FROM academic_years
        WHERE academic_year_id = NEW.academic_year_id
          AND is_deleted = FALSE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Invalid or deleted academic year.';
        END IF;

        IF NEW.tenant_id <> v_year_tenant THEN
            RAISE EXCEPTION
                'Academic year must belong to the same school.';
        END IF;

    END IF;


    -- Validate class when provided

    IF NEW.class_id IS NOT NULL THEN

        SELECT tenant_id
        INTO v_class_tenant
        FROM classes
        WHERE class_id = NEW.class_id
          AND is_deleted = FALSE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Invalid or deleted class.';
        END IF;

        IF NEW.tenant_id <> v_class_tenant THEN
            RAISE EXCEPTION
                'Class must belong to the same school.';
        END IF;

    END IF;


    -- Validate section when provided

    IF NEW.section_id IS NOT NULL THEN

        SELECT
            tenant_id,
            class_id,
            academic_year_id
        INTO
            v_section_tenant,
            v_section_class,
            v_section_year
        FROM sections
        WHERE section_id = NEW.section_id
          AND is_deleted = FALSE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Invalid or deleted section.';
        END IF;

        IF NEW.tenant_id <> v_section_tenant THEN
            RAISE EXCEPTION
                'Section must belong to the same school.';
        END IF;

        IF v_section_class <> NEW.class_id THEN
            RAISE EXCEPTION
                'Section does not belong to the selected class.';
        END IF;

        IF NEW.academic_year_id IS NOT NULL
           AND v_section_year <> NEW.academic_year_id THEN

            RAISE EXCEPTION
                'Section does not belong to the selected academic year.';

        END IF;

    END IF;


    RETURN NEW;

END;
$$;


-- =====================================================
-- Create Validation Trigger
-- =====================================================

CREATE TRIGGER trg_validate_school_notice

BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    class_id,
    section_id

ON school_notices

FOR EACH ROW

EXECUTE FUNCTION validate_school_notice();


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_school_notices_tenant
    ON school_notices(tenant_id);

CREATE INDEX idx_school_notices_academic_year
    ON school_notices(academic_year_id);

CREATE INDEX idx_school_notices_class
    ON school_notices(class_id);

CREATE INDEX idx_school_notices_section
    ON school_notices(section_id);

CREATE INDEX idx_school_notices_publication_date
    ON school_notices(publication_date);

CREATE INDEX idx_school_notices_status
    ON school_notices(publication_status);

CREATE INDEX idx_school_notices_deleted
    ON school_notices(is_deleted);


-- =====================================================
-- End of Migration 039
-- =====================================================