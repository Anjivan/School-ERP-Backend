
CREATE TABLE public.school_events (
    event_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    academic_year_id UUID
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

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
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_school_event_title
        CHECK (length(trim(event_title)) > 0),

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
                AND deleted_by IS NOT NULL
            )
        )
);

CREATE OR REPLACE FUNCTION public.validate_school_event()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_academic_tenant UUID;
    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
    v_school_status VARCHAR(20);
    v_school_deleted BOOLEAN;
    v_user_id UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'School event records cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.created_by IS DISTINCT FROM OLD.created_by
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Event tenant and creator identity are immutable';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Restore deleted events through an authorized restore workflow';
        END IF;
    END IF;

    SELECT status, is_deleted
    INTO v_school_status, v_school_deleted
    FROM public.schools
    WHERE tenant_id = NEW.tenant_id;

    IF NOT FOUND OR v_school_deleted IS TRUE THEN
        RAISE EXCEPTION
            'School does not exist or has been deleted';
    END IF;

    IF NEW.academic_year_id IS NOT NULL THEN
        SELECT tenant_id
        INTO v_academic_tenant
        FROM public.academic_years
        WHERE academic_year_id = NEW.academic_year_id
          AND is_deleted = FALSE;

        IF NOT FOUND OR v_academic_tenant <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Academic year does not belong to this school or is deleted';
        END IF;
    END IF;

    FOREACH v_user_id IN ARRAY
        ARRAY[NEW.created_by, NEW.updated_by, NEW.deleted_by]
    LOOP
        IF v_user_id IS NOT NULL THEN
            SELECT membership_status, is_deleted
            INTO v_membership_status, v_membership_deleted
            FROM public.school_memberships
            WHERE user_id = v_user_id
              AND tenant_id = NEW.tenant_id;

            IF NOT FOUND
               OR v_membership_status <> 'active'
               OR v_membership_deleted IS TRUE THEN
                RAISE EXCEPTION
                    'Event audit users must have active membership in this school';
            END IF;
        END IF;
    END LOOP;

    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_school_event
BEFORE INSERT OR UPDATE OR DELETE
ON public.school_events
FOR EACH ROW
EXECUTE FUNCTION public.validate_school_event();

CREATE INDEX idx_school_events_tenant
    ON public.school_events(tenant_id);

CREATE INDEX idx_school_events_dates
    ON public.school_events(tenant_id, start_datetime, end_datetime)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_school_events_status
    ON public.school_events(tenant_id, event_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_school_events_academic_year
    ON public.school_events(tenant_id, academic_year_id)
    WHERE is_deleted = FALSE;

ALTER TABLE public.school_events
ENABLE ROW LEVEL SECURITY;
