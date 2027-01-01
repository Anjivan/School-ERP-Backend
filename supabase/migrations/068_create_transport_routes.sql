
CREATE TABLE public.transport_routes (
    route_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    route_code VARCHAR(30) NOT NULL,
    route_name VARCHAR(150) NOT NULL,
    description TEXT,

    start_location VARCHAR(255) NOT NULL,
    end_location VARCHAR(255) NOT NULL,

    estimated_distance_km NUMERIC(8,2)
        CHECK (
            estimated_distance_km IS NULL
            OR estimated_distance_km >= 0
        ),

    estimated_duration_minutes INTEGER
        CHECK (
            estimated_duration_minutes IS NULL
            OR estimated_duration_minutes > 0
        ),

    route_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            route_status IN ('active', 'inactive')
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

    CONSTRAINT chk_transport_route_code
        CHECK (length(trim(route_code)) > 0),

    CONSTRAINT chk_transport_route_name
        CHECK (length(trim(route_name)) > 0),

    CONSTRAINT chk_transport_route_locations
        CHECK (
            length(trim(start_location)) > 0
            AND length(trim(end_location)) > 0
        ),

    CONSTRAINT chk_transport_route_deleted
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

CREATE UNIQUE INDEX uq_transport_route_code
    ON public.transport_routes (
        tenant_id,
        UPPER(TRIM(route_code))
    )
    WHERE is_deleted = FALSE;

CREATE OR REPLACE FUNCTION public.validate_transport_route()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
    v_user_id UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Transport routes cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.created_by IS DISTINCT FROM OLD.created_by
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Route tenant and creator identity are immutable';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Use the authorized restore workflow to restore a route';
        END IF;
    END IF;

    NEW.route_code := UPPER(TRIM(NEW.route_code));
    NEW.route_name := TRIM(NEW.route_name);
    NEW.start_location := TRIM(NEW.start_location);
    NEW.end_location := TRIM(NEW.end_location);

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
                    'Route audit users must have active membership in this school';
            END IF;
        END IF;
    END LOOP;

    IF NEW.is_deleted = TRUE
       AND (
           NEW.deleted_by IS NULL
           OR NEW.deleted_at IS NULL
       ) THEN
        RAISE EXCEPTION
            'Deleted routes must record deletion time and user';
    END IF;

    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_transport_route
BEFORE INSERT OR UPDATE OR DELETE
ON public.transport_routes
FOR EACH ROW
EXECUTE FUNCTION public.validate_transport_route();

CREATE INDEX idx_transport_routes_tenant
    ON public.transport_routes(tenant_id);

CREATE INDEX idx_transport_routes_status
    ON public.transport_routes(tenant_id, route_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_transport_routes_deleted
    ON public.transport_routes(tenant_id, is_deleted);

ALTER TABLE public.transport_routes
ENABLE ROW LEVEL SECURITY;
