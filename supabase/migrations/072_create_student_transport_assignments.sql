
CREATE TABLE public.student_transport_assignments (
    student_transport_assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    student_id UUID NOT NULL
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

    route_id UUID NOT NULL
        REFERENCES public.transport_routes(route_id)
        ON DELETE RESTRICT,

    pickup_stop_id UUID
        REFERENCES public.transport_route_stops(stop_id)
        ON DELETE RESTRICT,

    drop_stop_id UUID
        REFERENCES public.transport_route_stops(stop_id)
        ON DELETE RESTRICT,

    assignment_start_date DATE NOT NULL,
    assignment_end_date DATE,

    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            assignment_status IN ('active', 'completed', 'cancelled')
        ),

    transport_fee NUMERIC(12,2) NOT NULL DEFAULT 0
        CHECK (transport_fee >= 0),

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

    CONSTRAINT chk_student_transport_assignment_dates
        CHECK (
            assignment_end_date IS NULL
            OR assignment_end_date >= assignment_start_date
        ),

    CONSTRAINT chk_student_transport_assignment_deleted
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

CREATE OR REPLACE FUNCTION public.validate_student_transport_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_student_tenant UUID;
    v_student_deleted BOOLEAN;

    v_route_tenant UUID;
    v_route_deleted BOOLEAN;
    v_route_status VARCHAR(20);

    v_pickup_route UUID;
    v_pickup_tenant UUID;
    v_pickup_deleted BOOLEAN;
    v_pickup_status VARCHAR(20);

    v_drop_route UUID;
    v_drop_tenant UUID;
    v_drop_deleted BOOLEAN;
    v_drop_status VARCHAR(20);

    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
    v_user_id UUID;

    v_conflict BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Student transport assignment history cannot be permanently deleted';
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

        SELECT tenant_id, is_deleted
        INTO v_student_tenant, v_student_deleted
        FROM public.students
        WHERE student_id = NEW.student_id
        FOR UPDATE;

        IF NOT FOUND
           OR v_student_tenant <> NEW.tenant_id
           OR v_student_deleted = TRUE THEN
            RAISE EXCEPTION
                'Student must belong to the same school and be active';
        END IF;

        SELECT tenant_id, is_deleted, route_status
        INTO v_route_tenant, v_route_deleted, v_route_status
        FROM public.transport_routes
        WHERE route_id = NEW.route_id
        FOR UPDATE;

        IF NOT FOUND
           OR v_route_tenant <> NEW.tenant_id
           OR v_route_deleted = TRUE
           OR v_route_status <> 'active' THEN
            RAISE EXCEPTION
                'Student assignment requires an active route in the same school';
        END IF;

        IF NEW.pickup_stop_id IS NOT NULL THEN
            SELECT route_id, tenant_id, is_deleted, stop_status
            INTO v_pickup_route, v_pickup_tenant, v_pickup_deleted, v_pickup_status
            FROM public.transport_route_stops
            WHERE stop_id = NEW.pickup_stop_id;

            IF NOT FOUND
               OR v_pickup_route <> NEW.route_id
               OR v_pickup_tenant <> NEW.tenant_id
               OR v_pickup_deleted = TRUE
               OR v_pickup_status <> 'active' THEN
                RAISE EXCEPTION
                    'Pickup stop must be active and belong to the selected route';
            END IF;
        END IF;

        IF NEW.drop_stop_id IS NOT NULL THEN
            SELECT route_id, tenant_id, is_deleted, stop_status
            INTO v_drop_route, v_drop_tenant, v_drop_deleted, v_drop_status
            FROM public.transport_route_stops
            WHERE stop_id = NEW.drop_stop_id;

            IF NOT FOUND
               OR v_drop_route <> NEW.route_id
               OR v_drop_tenant <> NEW.tenant_id
               OR v_drop_deleted = TRUE
               OR v_drop_status <> 'active' THEN
                RAISE EXCEPTION
                    'Drop stop must be active and belong to the selected route';
            END IF;
        END IF;

        IF NEW.pickup_stop_id IS NOT NULL
           AND NEW.drop_stop_id IS NOT NULL
           AND NEW.pickup_stop_id = NEW.drop_stop_id THEN
            RAISE EXCEPTION
                'Pickup and drop stops must be different';
        END IF;

        PERFORM pg_advisory_xact_lock(
            hashtextextended(
                NEW.tenant_id::TEXT || ':student-transport:' || NEW.student_id::TEXT,
                0
            )
        );

        SELECT EXISTS (
            SELECT 1
            FROM public.student_transport_assignments a
            WHERE a.tenant_id = NEW.tenant_id
              AND a.student_id = NEW.student_id
              AND a.is_deleted = FALSE
              AND a.assignment_status = 'active'
              AND a.student_transport_assignment_id
                    IS DISTINCT FROM NEW.student_transport_assignment_id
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
                'Student already has an overlapping active transport assignment';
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

CREATE TRIGGER trg_validate_student_transport_assignment
BEFORE INSERT OR UPDATE OR DELETE
ON public.student_transport_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_student_transport_assignment();

CREATE INDEX idx_student_transport_assignments_student
    ON public.student_transport_assignments(tenant_id, student_id);

CREATE INDEX idx_student_transport_assignments_route
    ON public.student_transport_assignments(tenant_id, route_id);

CREATE INDEX idx_student_transport_assignments_dates
    ON public.student_transport_assignments(
        tenant_id,
        assignment_start_date,
        assignment_end_date
    )
    WHERE is_deleted = FALSE
      AND assignment_status = 'active';

ALTER TABLE public.student_transport_assignments
ENABLE ROW LEVEL SECURITY;
