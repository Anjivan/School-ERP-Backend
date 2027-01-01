
CREATE TABLE transport_vehicles (
    vehicle_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    vehicle_number VARCHAR(30) NOT NULL,

    vehicle_type VARCHAR(30) NOT NULL
        CHECK (
            vehicle_type IN ('bus', 'van', 'car', 'other')
        ),

    vehicle_model VARCHAR(100),

    seating_capacity INTEGER NOT NULL,

    insurance_expiry_date DATE,
    fitness_expiry_date DATE,
    permit_expiry_date DATE,

    vehicle_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            vehicle_status IN (
                'active',
                'inactive',
                'maintenance',
                'retired'
            )
        ),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID REFERENCES user_accounts(user_id),

    CONSTRAINT chk_transport_seating_capacity
        CHECK (seating_capacity > 0),

    CONSTRAINT chk_transport_vehicle_deleted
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

CREATE UNIQUE INDEX uq_transport_vehicle_number_active
    ON transport_vehicles(tenant_id, vehicle_number)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_transport_vehicles_tenant
    ON transport_vehicles(tenant_id);

CREATE INDEX idx_transport_vehicles_status
    ON transport_vehicles(tenant_id, vehicle_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_transport_vehicles_deleted
    ON transport_vehicles(tenant_id, is_deleted);
