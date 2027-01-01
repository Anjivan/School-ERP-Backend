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
            holiday_status IN (
                'active',
                'cancelled'
            )
        ),

    created_by UUID,

    updated_by UUID,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT chk_school_holiday_dates
        CHECK (end_date >= start_date),

    CONSTRAINT chk_school_holiday_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_school_holidays_tenant
    ON school_holidays(tenant_id);

CREATE INDEX idx_school_holidays_dates
    ON school_holidays(tenant_id, start_date, end_date);

CREATE INDEX idx_school_holidays_academic_year
    ON school_holidays(academic_year_id);