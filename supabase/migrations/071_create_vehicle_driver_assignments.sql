
CREATE TABLE public.vehicle_driver_assignments (
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    vehicle_id UUID NOT NULL
        REFERENCES public.transport_vehicles(vehicle_id)
        ON DELETE RESTRICT,

    driver_id UUID NOT NULL
        REFERENCES public.transport_drivers(driver_id)
        ON DELETE RESTRICT,

    assignment_start_date DATE NOT NULL,
    assignment_end_date DATE,

    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            assignment_status IN ('active', 'completed', 'cancelled')
        ),

    remarks TEXT,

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
                AND deleted_by IS NOT NULL
            )
        )
);

CREATE OR REPLACE FUNCTION public.validate_vehicle_driver_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_vehicle_tenant UUID;
    v_vehicle_deleted BOOLEAN;
    v_vehicle_status VARCHAR(20);

    v_driver_tenant UUID;
    v_driver_deleted BOOLEAN;
    v_driver_status VARCHAR(20);
    v_licence_expiry DATE;

    v_required_licence_valid_until DATE;

    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
    v_user_id UUID;

    v_conflict BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Vehicle-driver assignment history cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.created_by IS DISTINCT FROM OLD.created_by
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Assignment tenant and creator identity are immutable';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Use the authorized restore workflow to restore an assignment';
        END IF;
    END IF;

    IF NEW.is_deleted = FALSE
       AND NEW.assignment_status = 'active' THEN

        SELECT tenant_id, is_deleted, vehicle_status
        INTO v_vehicle_tenant, v_vehicle_deleted, v_vehicle_status
        FROM public.transport_vehicles
        WHERE vehicle_id = NEW.vehicle_id
        FOR UPDATE;

        IF NOT FOUND
           OR v_vehicle_tenant <> NEW.tenant_id
           OR v_vehicle_deleted = TRUE
           OR v_vehicle_status <> 'active' THEN
            RAISE EXCEPTION
                'Active assignment requires an active vehicle in the same school';
        END IF;

        SELECT tenant_id, is_deleted, driver_status, licence_expiry_date
        INTO v_driver_tenant, v_driver_deleted, v_driver_status, v_licence_expiry
        FROM public.transport_drivers
        WHERE driver_id = NEW.driver_id
        FOR UPDATE;

        v_required_licence_valid_until :=
            COALESCE(
                NEW.assignment_end_date,
                GREATEST(NEW.assignment_start_date, CURRENT_DATE)
            );

        IF NOT FOUND
           OR v_driver_tenant <> NEW.tenant_id
           OR v_driver_deleted = TRUE
           OR v_driver_status <> 'active'
           OR v_licence_expiry < v_required_licence_valid_until THEN
            RAISE EXCEPTION
                'Active assignment requires an eligible driver whose licence remains valid through the assignment period';
        END IF;

        PERFORM pg_advisory_xact_lock(
            hashtextextended(NEW.tenant_id::TEXT || ':vehicle:' || NEW.vehicle_id::TEXT, 0)
        );

        PERFORM pg_advisory_xact_lock(
            hashtextextended(NEW.tenant_id::TEXT || ':driver:' || NEW.driver_id::TEXT, 0)
        );

        SELECT EXISTS (
            SELECT 1
            FROM public.vehicle_driver_assignments a
            WHERE a.tenant_id = NEW.tenant_id
              AND a.is_deleted = FALSE
              AND a.assignment_status = 'active'
              AND a.assignment_id IS DISTINCT FROM NEW.assignment_id
              AND (
                  a.vehicle_id = NEW.vehicle_id
                  OR a.driver_id = NEW.driver_id
              )
              AND daterange(
                    a.assignment_start_date,
                    COALESCE(a.assignment_end_date + 1, 'infinity'::DATE),
                    '[)'
                  )
                  &&
                  daterange(
                    NEW.assignment_start_date,
                    COALESCE(NEW.assignment_end_date + 1, 'infinity'::DATE),
                    '[)'
                  )
        )
        INTO v_conflict;

        IF v_conflict THEN
            RAISE EXCEPTION
                'Vehicle or driver already has an overlapping active assignment';
        END IF;
    END IF;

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
                    'Assignment audit users must have active membership in this school';
            END IF;
        END IF;
    END LOOP;

    IF NEW.is_deleted = TRUE
       AND (
           NEW.deleted_by IS NULL
           OR NEW.deleted_at IS NULL
       ) THEN
        RAISE EXCEPTION
            'Deleted assignments must record deletion time and user';
    END IF;

    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_vehicle_driver_assignment
BEFORE INSERT OR UPDATE OR DELETE
ON public.vehicle_driver_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_vehicle_driver_assignment();

CREATE INDEX idx_vehicle_driver_assignments_vehicle
    ON public.vehicle_driver_assignments(tenant_id, vehicle_id);

CREATE INDEX idx_vehicle_driver_assignments_driver
    ON public.vehicle_driver_assignments(tenant_id, driver_id);

CREATE INDEX idx_vehicle_driver_assignments_dates
    ON public.vehicle_driver_assignments(
        tenant_id,
        assignment_start_date,
        assignment_end_date
    )
    WHERE is_deleted = FALSE
      AND assignment_status = 'active';

ALTER TABLE public.vehicle_driver_assignments
ENABLE ROW LEVEL SECURITY;
