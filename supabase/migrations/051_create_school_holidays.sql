
CREATE TABLE school_holidays (
    holiday_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    academic_year_id UUID
        REFERENCES academic_years(academic_year_id),

    holiday_name VARCHAR(150) NOT NULL,

    holiday_description TEXT,

    holiday_type VARCHAR(30) NOT NULL DEFAULT 'other'
        CHECK (
            holiday_type IN (
                'public',
                'festival',
                'vacation',
                'special',
                'other'
            )
        ),

    start_date DATE NOT NULL,

    end_date DATE NOT NULL,

    is_recurring BOOLEAN NOT NULL DEFAULT FALSE,

    holiday_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            holiday_status IN ('active', 'cancelled')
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

    CONSTRAINT chk_school_holiday_dates
        CHECK (end_date >= start_date),

    CONSTRAINT chk_school_holiday_deleted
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

-- Validate academic year belongs to the same school.

CREATE OR REPLACE FUNCTION validate_school_holiday()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_academic_tenant_id UUID;
BEGIN
    IF NEW.academic_year_id IS NOT NULL THEN

        SELECT tenant_id
        INTO v_academic_tenant_id
        FROM academic_years
        WHERE academic_year_id = NEW.academic_year_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Academic year does not exist';
        END IF;

        IF v_academic_tenant_id <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Holiday and academic year must belong to the same school';
        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_school_holiday
BEFORE INSERT OR UPDATE OF tenant_id, academic_year_id
ON school_holidays
FOR EACH ROW
EXECUTE FUNCTION validate_school_holiday();

-- Indexes

CREATE INDEX idx_school_holidays_tenant
    ON school_holidays(tenant_id);

CREATE INDEX idx_school_holidays_dates
    ON school_holidays(tenant_id, start_date, end_date);

CREATE INDEX idx_school_holidays_academic_year
    ON school_holidays(academic_year_id);

CREATE INDEX idx_school_holidays_status
    ON school_holidays(tenant_id, holiday_status)
    WHERE is_deleted = FALSE;
