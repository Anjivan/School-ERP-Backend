
CREATE TABLE school_working_days (
    working_day_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    day_of_week SMALLINT NOT NULL
        CHECK (day_of_week BETWEEN 0 AND 6),

    is_working_day BOOLEAN NOT NULL DEFAULT TRUE,

    school_start_time TIME,

    school_end_time TIME,

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT uq_school_working_day
        UNIQUE (tenant_id, day_of_week),

    CONSTRAINT chk_school_working_hours
        CHECK (
            (school_start_time IS NULL AND school_end_time IS NULL)
            OR
            (
                school_start_time IS NOT NULL
                AND school_end_time IS NOT NULL
                AND school_end_time > school_start_time
            )
        ),

    CONSTRAINT chk_school_working_day_deleted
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

CREATE INDEX idx_school_working_days_tenant
    ON school_working_days(tenant_id);

CREATE INDEX idx_school_working_days_active
    ON school_working_days(tenant_id, day_of_week)
    WHERE is_deleted = FALSE;
