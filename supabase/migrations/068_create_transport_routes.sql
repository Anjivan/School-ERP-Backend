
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
            route_status IN ('active', 'inactive')
        ),

    remarks TEXT,

    created_by UUID REFERENCES user_accounts(user_id),
    updated_by UUID REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID REFERENCES user_accounts(user_id),

    CONSTRAINT chk_transport_route_duration
        CHECK (
            estimated_duration_minutes IS NULL
            OR estimated_duration_minutes > 0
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
            )
        )
);

CREATE UNIQUE INDEX uq_transport_route_code_active
    ON transport_routes(tenant_id, route_code)
    WHERE is_deleted = FALSE;

CREATE OR REPLACE FUNCTION validate_transport_route()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_user_id UUID;
BEGIN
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
                'Route users must be active members of the same school';
        END IF;
    END LOOP;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_transport_route
BEFORE INSERT OR UPDATE ON transport_routes
FOR EACH ROW
EXECUTE FUNCTION validate_transport_route();

CREATE INDEX idx_transport_routes_tenant
    ON transport_routes(tenant_id);

CREATE INDEX idx_transport_routes_status
    ON transport_routes(tenant_id, route_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_transport_routes_deleted
    ON transport_routes(tenant_id, is_deleted);
