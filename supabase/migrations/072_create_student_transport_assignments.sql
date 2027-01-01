
CREATE TABLE student_transport_assignments (
    transport_assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    student_id UUID NOT NULL
        REFERENCES students(student_id),

    enrollment_id UUID NOT NULL
        REFERENCES student_enrollments(enrollment_id),

    route_id UUID NOT NULL
        REFERENCES transport_routes(route_id),

    pickup_stop_id UUID NOT NULL
        REFERENCES transport_route_stops(stop_id),

    drop_stop_id UUID NOT NULL
        REFERENCES transport_route_stops(stop_id),

    assignment_start_date DATE NOT NULL,
    assignment_end_date DATE,

    transport_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            transport_status IN (
                'active',
                'inactive',
                'completed',
                'cancelled'
            )
        ),

    monthly_transport_fee NUMERIC(12,2) NOT NULL DEFAULT 0,

    remarks TEXT,

    created_by UUID REFERENCES user_accounts(user_id),
    updated_by UUID REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID REFERENCES user_accounts(user_id),

    CONSTRAINT chk_student_transport_dates
        CHECK (
            assignment_end_date IS NULL
            OR assignment_end_date >= assignment_start_date
        ),

    CONSTRAINT chk_student_transport_fee
        CHECK (monthly_transport_fee >= 0),

    CONSTRAINT chk_student_transport_deleted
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

CREATE OR REPLACE FUNCTION validate_student_transport_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_student_tenant UUID;
    v_enrollment_tenant UUID;
    v_enrollment_student UUID;
    v_route_tenant UUID;
    v_pickup_route UUID;
    v_drop_route UUID;
    v_user_id UUID;
BEGIN
    -- Validate student
    SELECT tenant_id
    INTO v_student_tenant
    FROM students
    WHERE student_id = NEW.student_id
      AND is_deleted = FALSE;

    IF NOT FOUND OR v_student_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Student does not belong to this school or is deleted';
    END IF;

    -- Validate enrollment and ensure it belongs to this student
    SELECT tenant_id, student_id
    INTO v_enrollment_tenant, v_enrollment_student
    FROM student_enrollments
    WHERE enrollment_id = NEW.enrollment_id
      AND is_deleted = FALSE;

    IF NOT FOUND
       OR v_enrollment_tenant <> NEW.tenant_id
       OR v_enrollment_student <> NEW.student_id
    THEN
        RAISE EXCEPTION
            'Enrollment does not belong to this student and school';
    END IF;

    -- Validate route
    SELECT tenant_id
    INTO v_route_tenant
    FROM transport_routes
    WHERE route_id = NEW.route_id
      AND is_deleted = FALSE
      AND route_status = 'active';

    IF NOT FOUND OR v_route_tenant <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Route must be active and belong to this school';
    END IF;

    -- Validate pickup stop
    SELECT route_id
    INTO v_pickup_route
    FROM transport_route_stops
    WHERE stop_id = NEW.pickup_stop_id
      AND tenant_id = NEW.tenant_id
      AND is_deleted = FALSE
      AND stop_status = 'active';

    IF NOT FOUND OR v_pickup_route <> NEW.route_id THEN
        RAISE EXCEPTION
            'Pickup stop must be active and belong to the selected route';
    END IF;

    -- Validate drop stop
    SELECT route_id
    INTO v_drop_route
    FROM transport_route_stops
    WHERE stop_id = NEW.drop_stop_id
      AND tenant_id = NEW.tenant_id
      AND is_deleted = FALSE
      AND stop_status = 'active';

    IF NOT FOUND OR v_drop_route <> NEW.route_id THEN
        RAISE EXCEPTION
            'Drop stop must be active and belong to the selected route';
    END IF;

    IF NEW.pickup_stop_id = NEW.drop_stop_id THEN
        RAISE EXCEPTION
            'Pickup and drop stops cannot be the same';
    END IF;

    -- Validate users performing changes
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

    -- Prevent overlapping active transport assignments for one student
    IF NEW.is_deleted = FALSE
       AND NEW.transport_status = 'active'
    THEN
        IF EXISTS (
            SELECT 1
            FROM student_transport_assignments a
            WHERE a.transport_assignment_id
                    <> NEW.transport_assignment_id
              AND a.tenant_id = NEW.tenant_id
              AND a.student_id = NEW.student_id
              AND a.is_deleted = FALSE
              AND a.transport_status = 'active'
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
                'Student already has an overlapping active transport assignment';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_student_transport_assignment
BEFORE INSERT OR UPDATE ON student_transport_assignments
FOR EACH ROW
EXECUTE FUNCTION validate_student_transport_assignment();

CREATE INDEX idx_student_transport_tenant
    ON student_transport_assignments(tenant_id);

CREATE INDEX idx_student_transport_student
    ON student_transport_assignments(student_id);

CREATE INDEX idx_student_transport_enrollment
    ON student_transport_assignments(enrollment_id);

CREATE INDEX idx_student_transport_route
    ON student_transport_assignments(route_id);

CREATE INDEX idx_student_transport_status
    ON student_transport_assignments(tenant_id, transport_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_student_transport_dates
    ON student_transport_assignments(
        tenant_id,
        assignment_start_date,
        assignment_end_date
    )
    WHERE is_deleted = FALSE;

CREATE INDEX idx_student_transport_deleted
    ON student_transport_assignments(tenant_id, is_deleted);
