
CREATE TABLE transport_route_stops (
    stop_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    route_id UUID NOT NULL
        REFERENCES transport_routes(route_id),

    stop_name VARCHAR(150) NOT NULL,
    stop_description TEXT,

    stop_order INTEGER NOT NULL,

    pickup_time TIME,
    drop_time TIME,

    latitude NUMERIC(10,7),
    longitude NUMERIC(10,7),

    stop_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            stop_status IN ('active', 'inactive')
        ),

    created_by UUID REFERENCES user_accounts(user_id),
    updated_by UUID REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID REFERENCES user_accounts(user_id),

    CONSTRAINT chk_transport_stop_order
        CHECK (stop_order > 0),

    CONSTRAINT chk_transport_stop_latitude
        CHECK (
            latitude IS NULL
            OR latitude BETWEEN -90 AND 90
        ),

    CONSTRAINT chk_transport_stop_longitude
        CHECK (
            longitude IS NULL
            OR longitude BETWEEN -180 AND 180
        ),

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
            )
        )
);

CREATE UNIQUE INDEX uq_transport_route_stop_order_active
    ON transport_route_stops(route_id, stop_order)
    WHERE is_deleted = FALSE;

CREATE OR REPLACE FUNCTION validate_transport_route_stop()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_route_tenant UUID;
    v_user_id UUID;
BEGIN
    SELECT tenant_id
    INTO v_route_tenant
    FROM transport_routes
    WHERE route_id = NEW.route_id
      AND is_deleted = FALSE;

    IF NOT FOUND OR v_route_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Transport route does not belong to this school or is deleted';
    END IF;

    FOREACH v_user_id IN ARRAY
        ARRAY[NEW.created_by, NEW.updated_by, NEW.deleted_by]
    LOOP
        IF v_user_id IS NOT NULL
           AND NOT EXISTS (
                SELECT 1
                FROM school_memberships
                WHERE user_id = v_user_id
                  AND tenant_id = NEW.tenant_id
                  AND is_active = TRUE
           )
        THEN
            RAISE EXCEPTION
                'Stop users must be active members of the same school';
        END IF;
    END LOOP;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_transport_route_stop
BEFORE INSERT OR UPDATE ON transport_route_stops
FOR EACH ROW
EXECUTE FUNCTION validate_transport_route_stop();

CREATE INDEX idx_transport_route_stops_tenant
    ON transport_route_stops(tenant_id);

CREATE INDEX idx_transport_route_stops_route
    ON transport_route_stops(route_id);

CREATE INDEX idx_transport_route_stops_order
    ON transport_route_stops(route_id, stop_order)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_transport_route_stops_deleted
    ON transport_route_stops(tenant_id, is_deleted);
