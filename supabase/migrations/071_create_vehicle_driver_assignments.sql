CREATE TABLE vehicle_driver_assignments (
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    vehicle_id UUID NOT NULL
        REFERENCES transport_vehicles(vehicle_id),

    driver_id UUID NOT NULL
        REFERENCES transport_drivers(driver_id),

    assignment_start_date DATE NOT NULL,

    assignment_end_date DATE,

    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            assignment_status IN (
                'active',
                'completed',
                'cancelled'
            )
        ),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT chk_vehicle_driver_assignment_dates
        CHECK (
            assignment_end_date IS NULL
            OR assignment_end_date >= assignment_start_date
        ),

    CONSTRAINT chk_vehicle_driver_assignment_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_vehicle_driver_assignments_tenant
    ON vehicle_driver_assignments(tenant_id);

CREATE INDEX idx_vehicle_driver_assignments_vehicle
    ON vehicle_driver_assignments(vehicle_id);

CREATE INDEX idx_vehicle_driver_assignments_driver
    ON vehicle_driver_assignments(driver_id);

CREATE INDEX idx_vehicle_driver_assignments_status
    ON vehicle_driver_assignments(tenant_id, assignment_status);