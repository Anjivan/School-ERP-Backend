
CREATE TABLE transport_drivers (
    driver_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    staff_id UUID REFERENCES staff(staff_id),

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
            driver_status IN ('active', 'inactive', 'suspended')
        ),

    remarks TEXT,

    created_by UUID REFERENCES user_accounts(user_id),
    updated_by UUID REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID REFERENCES user_accounts(user_id),

    CONSTRAINT chk_transport_driver_deleted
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

CREATE UNIQUE INDEX uq_transport_driver_license_active
    ON transport_drivers(tenant_id, driving_license_number)
    WHERE is_deleted = FALSE;

CREATE OR REPLACE FUNCTION validate_transport_driver()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_staff_tenant UUID;
    v_user_id UUID;
BEGIN
    IF NEW.staff_id IS NOT NULL THEN
        SELECT tenant_id
        INTO v_staff_tenant
        FROM staff
        WHERE staff_id = NEW.staff_id
          AND is_deleted = FALSE;

        IF NOT FOUND OR v_staff_tenant <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Linked staff member does not belong to this school or is deleted';
        END IF;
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
                'Driver users must be active members of the same school';
        END IF;
    END LOOP;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_transport_driver
BEFORE INSERT OR UPDATE ON transport_drivers
FOR EACH ROW
EXECUTE FUNCTION validate_transport_driver();

CREATE INDEX idx_transport_drivers_tenant
    ON transport_drivers(tenant_id);

CREATE INDEX idx_transport_drivers_status
    ON transport_drivers(tenant_id, driver_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_transport_drivers_staff
    ON transport_drivers(staff_id)
    WHERE staff_id IS NOT NULL;

CREATE INDEX idx_transport_drivers_deleted
    ON transport_drivers(tenant_id, is_deleted);
