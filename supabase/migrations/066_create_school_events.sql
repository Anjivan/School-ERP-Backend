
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

    created_by UUID REFERENCES user_accounts(user_id),
    updated_by UUID REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID REFERENCES user_accounts(user_id),

    CONSTRAINT chk_school_event_dates
        CHECK (end_datetime > start_datetime),

    CONSTRAINT chk_school_event_deleted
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
            )
        )
);

CREATE OR REPLACE FUNCTION validate_school_event()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_academic_tenant UUID;
    v_user_tenant UUID;
BEGIN
    IF NEW.academic_year_id IS NOT NULL THEN
        SELECT tenant_id
        INTO v_academic_tenant
        FROM academic_years
        WHERE academic_year_id = NEW.academic_year_id
          AND is_deleted = FALSE;

        IF NOT FOUND OR v_academic_tenant <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Academic year does not belong to this school or is deleted';
        END IF;
    END IF;

    IF NEW.created_by IS NOT NULL THEN
        SELECT tenant_id
        INTO v_user_tenant
        FROM school_memberships
        WHERE user_id = NEW.created_by
          AND tenant_id = NEW.tenant_id
          AND is_active = TRUE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Event creator must be an active member of this school';
        END IF;
    END IF;

    IF NEW.updated_by IS NOT NULL THEN
        SELECT tenant_id
        INTO v_user_tenant
        FROM school_memberships
        WHERE user_id = NEW.updated_by
          AND tenant_id = NEW.tenant_id
          AND is_active = TRUE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Event updater must be an active member of this school';
        END IF;
    END IF;

    IF NEW.deleted_by IS NOT NULL THEN
        SELECT tenant_id
        INTO v_user_tenant
        FROM school_memberships
        WHERE user_id = NEW.deleted_by
          AND tenant_id = NEW.tenant_id
          AND is_active = TRUE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Event deleter must be an active member of this school';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_school_event
BEFORE INSERT OR UPDATE ON school_events
FOR EACH ROW
EXECUTE FUNCTION validate_school_event();

CREATE INDEX idx_school_events_tenant
    ON school_events(tenant_id);

CREATE INDEX idx_school_events_dates
    ON school_events(tenant_id, start_datetime, end_datetime)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_school_events_status
    ON school_events(tenant_id, event_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_school_events_academic_year
    ON school_events(tenant_id, academic_year_id)
    WHERE is_deleted = FALSE;
