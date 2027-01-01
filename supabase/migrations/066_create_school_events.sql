CREATE TABLE school_events (
    event_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    academic_year_id UUID
        REFERENCES academic_years(academic_year_id),

    event_title VARCHAR(200) NOT NULL,

    event_description TEXT,

    event_type VARCHAR(50) NOT NULL DEFAULT 'other'
        CHECK (
            event_type IN (
                'academic',
                'sports',
                'cultural',
                'meeting',
                'celebration',
                'other'
            )
        ),

    start_datetime TIMESTAMPTZ NOT NULL,

    end_datetime TIMESTAMPTZ NOT NULL,

    venue VARCHAR(200),

    target_audience VARCHAR(30) NOT NULL DEFAULT 'all'
        CHECK (
            target_audience IN (
                'all',
                'students',
                'parents',
                'teachers',
                'staff'
            )
        ),

    event_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            event_status IN (
                'draft',
                'published',
                'cancelled',
                'completed'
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

    CONSTRAINT chk_school_event_dates
        CHECK (end_datetime > start_datetime),

    CONSTRAINT chk_school_event_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_school_events_tenant
    ON school_events(tenant_id);

CREATE INDEX idx_school_events_dates
    ON school_events(tenant_id, start_datetime, end_datetime);

CREATE INDEX idx_school_events_status
    ON school_events(tenant_id, event_status);