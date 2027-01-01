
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

    created_by UUID REFERENCES user_accounts(user_id),
    updated_by UUID REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID REFERENCES user_accounts(user_id),

    CONSTRAINT chk_vehicle_driver_assignment_dates
        CHECK (
            assignment_end_date IS NULL
            OR assignment_end_date >= assignment_start_date
        ),

    CONSTRAINT chk_vehicle_driver_assignment_deleted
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

CREATE OR REPLACE FUNCTION validate_vehicle_driver_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_vehicle_tenant UUID;
    v_driver_tenant UUID;
    v_user_id UUID;
BEGIN
    SELECT tenant_id
    INTO v_vehicle_tenant
    FROM transport_vehicles
    WHERE vehicle_id = NEW.vehicle_id
      AND is_deleted = FALSE
      AND vehicle_status = 'active';

    IF NOT FOUND OR v_vehicle_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Vehicle must be active and belong to this school';
    END IF;

    SELECT tenant_id
    INTO v_driver_tenant
    FROM transport_drivers
    WHERE driver_id = NEW.driver_id
      AND is_deleted = FALSE
      AND driver_status = 'active';

    IF NOT FOUND OR v_driver_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Driver must be active and belong to this school';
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
                'Assignment users must be active members of the same school';
        END IF;
    END LOOP;

    IF NEW.is_deleted = FALSE
       AND NEW.assignment_status = 'active'
    THEN
        IF EXISTS (
            SELECT 1
            FROM vehicle_driver_assignments a
            WHERE a.assignment_id <> NEW.assignment_id
              AND a.tenant_id = NEW.tenant_id
              AND a.is_deleted = FALSE
              AND a.assignment_status = 'active'
              AND (
                  a.vehicle_id = NEW.vehicle_id
                  OR a.driver_id = NEW.driver_id
              )
              AND daterange(
                    a.assignment_start_date,
                    COALESCE(a.assignment_end_date, 'infinity'::date),
                    '[]'
                  )
                  &&
                  daterange(
                    NEW.assignment_start_date,
                    COALESCE(NEW.assignment_end_date, 'infinity'::date),
                    '[]'
                  )
        ) THEN
            RAISE EXCEPTION
                'Vehicle or driver already has an overlapping active assignment';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_vehicle_driver_assignment
BEFORE INSERT OR UPDATE ON vehicle_driver_assignments
FOR EACH ROW
EXECUTE FUNCTION validate_vehicle_driver_assignment();

CREATE INDEX idx_vehicle_driver_assignments_tenant
    ON vehicle_driver_assignments(tenant_id);

CREATE INDEX idx_vehicle_driver_assignments_vehicle
    ON vehicle_driver_assignments(vehicle_id);

CREATE INDEX idx_vehicle_driver_assignments_driver
    ON vehicle_driver_assignments(driver_id);

CREATE INDEX idx_vehicle_driver_assignments_status
    ON vehicle_driver_assignments(tenant_id, assignment_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_vehicle_driver_assignments_deleted
    ON vehicle_driver_assignments(tenant_id, is_deleted);
