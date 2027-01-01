
CREATE TABLE public.transport_vehicles (
    vehicle_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    vehicle_number VARCHAR(30) NOT NULL,
    vehicle_type VARCHAR(50) NOT NULL,
    vehicle_make VARCHAR(100),
    vehicle_model VARCHAR(100),

    seating_capacity INTEGER NOT NULL
        CHECK (seating_capacity > 0),

    registration_date DATE,
    insurance_expiry_date DATE,
    fitness_expiry_date DATE,
    permit_expiry_date DATE,

    vehicle_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            vehicle_status IN ('active', 'inactive', 'maintenance')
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

    CONSTRAINT chk_transport_vehicle_number
        CHECK (length(trim(vehicle_number)) > 0),

    CONSTRAINT chk_transport_vehicle_type
        CHECK (length(trim(vehicle_type)) > 0),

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
                AND deleted_by IS NOT NULL
            )
        )
);

CREATE UNIQUE INDEX uq_transport_vehicle_number
    ON public.transport_vehicles(
        tenant_id,
        UPPER(TRIM(vehicle_number))
    )
    WHERE is_deleted = FALSE;

CREATE OR REPLACE FUNCTION public.validate_transport_vehicle()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
    v_user_id UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Transport vehicle records cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.created_by IS DISTINCT FROM OLD.created_by
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Vehicle tenant and creator identity are immutable';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Restore deleted vehicles through an authorized restore workflow';
        END IF;
    END IF;

    NEW.vehicle_number := UPPER(TRIM(NEW.vehicle_number));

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
                    'Vehicle audit users must have active membership in this school';
            END IF;
        END IF;
    END LOOP;

    IF NEW.is_deleted = TRUE
       AND (NEW.deleted_by IS NULL OR NEW.deleted_at IS NULL) THEN
        RAISE EXCEPTION
            'Deleted vehicles must record deletion time and user';
    END IF;

    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_transport_vehicle
BEFORE INSERT OR UPDATE OR DELETE
ON public.transport_vehicles
FOR EACH ROW
EXECUTE FUNCTION public.validate_transport_vehicle();

CREATE INDEX idx_transport_vehicles_tenant
    ON public.transport_vehicles(tenant_id);

CREATE INDEX idx_transport_vehicles_status
    ON public.transport_vehicles(tenant_id, vehicle_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_transport_vehicles_deleted
    ON public.transport_vehicles(tenant_id, is_deleted);

ALTER TABLE public.transport_vehicles
ENABLE ROW LEVEL SECURITY;
