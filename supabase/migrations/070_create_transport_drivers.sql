
CREATE TABLE public.transport_drivers (
    driver_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    staff_id UUID
        REFERENCES public.staff(staff_id)
        ON DELETE RESTRICT,

    driver_name VARCHAR(150) NOT NULL,
    phone_number VARCHAR(20) NOT NULL,
    alternate_phone_number VARCHAR(20),

    licence_number VARCHAR(50) NOT NULL,
    licence_type VARCHAR(30),
    licence_expiry_date DATE NOT NULL,

    address TEXT,

    driver_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            driver_status IN ('active', 'inactive', 'suspended')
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

    CONSTRAINT chk_transport_driver_name
        CHECK (length(trim(driver_name)) > 0),

    CONSTRAINT chk_transport_driver_phone
        CHECK (length(trim(phone_number)) > 0),

    CONSTRAINT chk_transport_driver_licence
        CHECK (length(trim(licence_number)) > 0),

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
                AND deleted_by IS NOT NULL
            )
        )
);

CREATE UNIQUE INDEX uq_transport_driver_licence
    ON public.transport_drivers (
        tenant_id,
        UPPER(TRIM(licence_number))
    )
    WHERE is_deleted = FALSE;

CREATE UNIQUE INDEX uq_transport_driver_staff
    ON public.transport_drivers (tenant_id, staff_id)
    WHERE staff_id IS NOT NULL
      AND is_deleted = FALSE;

CREATE OR REPLACE FUNCTION public.validate_transport_driver()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_staff_tenant UUID;
    v_staff_deleted BOOLEAN;

    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
    v_user_id UUID;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Transport driver records cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.created_by IS DISTINCT FROM OLD.created_by
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Driver tenant and creator identity are immutable';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Use the authorized restore workflow to restore a driver';
        END IF;
    END IF;

    IF NEW.staff_id IS NOT NULL THEN
        SELECT tenant_id, is_deleted
        INTO v_staff_tenant, v_staff_deleted
        FROM public.staff
        WHERE staff_id = NEW.staff_id;

        IF NOT FOUND
           OR v_staff_tenant <> NEW.tenant_id
           OR v_staff_deleted = TRUE THEN
            RAISE EXCEPTION
                'Driver staff reference must belong to the same school and be active';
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
                    'Driver audit users must have active membership in this school';
            END IF;
        END IF;
    END LOOP;

    IF NEW.is_deleted = TRUE
       AND (
           NEW.deleted_by IS NULL
           OR NEW.deleted_at IS NULL
       ) THEN
        RAISE EXCEPTION
            'Deleted drivers must record deletion time and user';
    END IF;

    NEW.driver_name := TRIM(NEW.driver_name);
    NEW.licence_number := UPPER(TRIM(NEW.licence_number));
    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_transport_driver
BEFORE INSERT OR UPDATE OR DELETE
ON public.transport_drivers
FOR EACH ROW
EXECUTE FUNCTION public.validate_transport_driver();

CREATE INDEX idx_transport_drivers_tenant
    ON public.transport_drivers(tenant_id);

CREATE INDEX idx_transport_drivers_status
    ON public.transport_drivers(tenant_id, driver_status)
    WHERE is_deleted = FALSE;

ALTER TABLE public.transport_drivers
ENABLE ROW LEVEL SECURITY;
