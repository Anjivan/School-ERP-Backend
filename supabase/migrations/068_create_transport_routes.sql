CREATE TABLE transport_routes (
    route_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    route_code VARCHAR(50) NOT NULL,

    route_name VARCHAR(150) NOT NULL,

    route_description TEXT,

    starting_point VARCHAR(200),

    ending_point VARCHAR(200),

    estimated_duration_minutes INTEGER,

    route_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            route_status IN (
                'active',
                'inactive'
            )
        ),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT uq_transport_route_code
        UNIQUE (tenant_id, route_code),

    CONSTRAINT chk_transport_route_duration
        CHECK (
            estimated_duration_minutes IS NULL
            OR estimated_duration_minutes > 0
        ),

    CONSTRAINT chk_transport_route_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_transport_routes_tenant
    ON transport_routes(tenant_id);

CREATE INDEX idx_transport_routes_status
    ON transport_routes(tenant_id, route_status);