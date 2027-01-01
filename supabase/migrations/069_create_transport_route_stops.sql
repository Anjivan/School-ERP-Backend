
CREATE TABLE public.transport_route_stops (
    stop_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    route_id UUID NOT NULL
        REFERENCES public.transport_routes(route_id)
        ON DELETE RESTRICT,

    stop_name VARCHAR(150) NOT NULL,
    stop_address TEXT,

    stop_sequence INTEGER NOT NULL
        CHECK (stop_sequence > 0),

    pickup_time TIME,
    drop_time TIME,

    stop_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (stop_status IN ('active', 'inactive')),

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

    CONSTRAINT chk_transport_stop_name
        CHECK (length(trim(stop_name)) > 0),

    CONSTRAINT chk_transport_stop_deleted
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
        ),

    CONSTRAINT uq_transport_stop_sequence
        UNIQUE (tenant_id, route_id, stop_sequence)
);

CREATE UNIQUE INDEX uq_transport_stop_name_per_route
    ON public.transport_route_stops (
        tenant_id,
        route_id,
        UPPER(TRIM(stop_name))
    )
    WHERE is_deleted = FALSE;

CREATE OR REPLACE FUNCTION public.validate_transport_route_stop()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_route_tenant UUID;
    v_route_deleted BOOLEAN;
    v_route_status VARCHAR(20);

    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
    v_user_id UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Transport route stops cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.created_by IS DISTINCT FROM OLD.created_by
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Stop tenant and creator identity are immutable';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Use the authorized restore workflow to restore a stop';
        END IF;
    END IF;

    SELECT tenant_id, is_deleted, route_status
    INTO v_route_tenant, v_route_deleted, v_route_status
    FROM public.transport_routes
    WHERE route_id = NEW.route_id;

    IF NOT FOUND
       OR v_route_tenant <> NEW.tenant_id
       OR v_route_deleted = TRUE THEN
        RAISE EXCEPTION
            'Route stop must reference a valid route in the same school';
    END IF;

    IF NEW.is_deleted = FALSE
       AND v_route_status <> 'active' THEN
        RAISE EXCEPTION
            'Active stops require an active route';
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
                    'Stop audit users must have active membership in this school';
            END IF;
        END IF;
    END LOOP;

    IF NEW.is_deleted = TRUE
       AND (
           NEW.deleted_by IS NULL
           OR NEW.deleted_at IS NULL
       ) THEN
        RAISE EXCEPTION
            'Deleted stops must record deletion time and user';
    END IF;

    NEW.stop_name := TRIM(NEW.stop_name);
    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_transport_route_stop
BEFORE INSERT OR UPDATE OR DELETE
ON public.transport_route_stops
FOR EACH ROW
EXECUTE FUNCTION public.validate_transport_route_stop();

CREATE INDEX idx_transport_route_stops_route
    ON public.transport_route_stops(tenant_id, route_id);

CREATE INDEX idx_transport_route_stops_sequence
    ON public.transport_route_stops(route_id, stop_sequence);

CREATE INDEX idx_transport_route_stops_status
    ON public.transport_route_stops(tenant_id, stop_status)
    WHERE is_deleted = FALSE;

ALTER TABLE public.transport_route_stops
ENABLE ROW LEVEL SECURITY;

