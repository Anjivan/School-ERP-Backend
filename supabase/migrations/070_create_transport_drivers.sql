CREATE TABLE transport_drivers (
    driver_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    staff_id UUID
        REFERENCES staff(staff_id),

    driver_name VARCHAR(150) NOT NULL,

    phone VARCHAR(20) NOT NULL,

    alternate_phone VARCHAR(20),

    driving_license_number VARCHAR(100) NOT NULL,

    license_expiry_date DATE NOT NULL,

    address TEXT,

    emergency_contact_name VARCHAR(150),

    emergency_contact_phone VARCHAR(20),

    driver_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            driver_status IN (
                'active',
                'inactive',
                'suspended'
            )
        ),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT uq_transport_driver_license
        UNIQUE (tenant_id, driving_license_number),

    CONSTRAINT chk_transport_driver_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_transport_drivers_tenant
    ON transport_drivers(tenant_id);

CREATE INDEX idx_transport_drivers_status
    ON transport_drivers(tenant_id, driver_status);

CREATE INDEX idx_transport_drivers_staff
    ON transport_drivers(staff_id);