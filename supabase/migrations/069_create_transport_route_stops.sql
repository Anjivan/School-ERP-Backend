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
            stop_status IN (
                'active',
                'inactive'
            )
        ),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT uq_transport_route_stop_order
        UNIQUE (route_id, stop_order),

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
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_transport_route_stops_tenant
    ON transport_route_stops(tenant_id);

CREATE INDEX idx_transport_route_stops_route
    ON transport_route_stops(route_id);

CREATE INDEX idx_transport_route_stops_order
    ON transport_route_stops(route_id, stop_order);