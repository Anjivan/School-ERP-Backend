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

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT chk_student_transport_dates
        CHECK (
            assignment_end_date IS NULL
            OR assignment_end_date >= assignment_start_date
        ),

    CONSTRAINT chk_student_transport_fee
        CHECK (monthly_transport_fee >= 0),

    CONSTRAINT chk_student_transport_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_student_transport_tenant
    ON student_transport_assignments(tenant_id);

CREATE INDEX idx_student_transport_student
    ON student_transport_assignments(student_id);

CREATE INDEX idx_student_transport_enrollment
    ON student_transport_assignments(enrollment_id);

CREATE INDEX idx_student_transport_route
    ON student_transport_assignments(route_id);

CREATE INDEX idx_student_transport_status
    ON student_transport_assignments(tenant_id, transport_status);