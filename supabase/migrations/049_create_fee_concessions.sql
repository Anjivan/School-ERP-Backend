CREATE TABLE fee_concessions (
    concession_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    enrollment_id UUID NOT NULL
        REFERENCES student_enrollments(enrollment_id),

    student_fee_assignment_id UUID
        REFERENCES student_fee_assignments(assignment_id),

    fee_category_id UUID
        REFERENCES fee_categories(fee_category_id),

    concession_name VARCHAR(150) NOT NULL,

    concession_type VARCHAR(20) NOT NULL
        CHECK (
            concession_type IN (
                'percentage',
                'fixed_amount'
            )
        ),

    concession_value NUMERIC(12,2) NOT NULL,

    reason TEXT NOT NULL,

    application_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (
            application_status IN (
                'pending',
                'approved',
                'rejected',
                'cancelled'
            )
        ),

    approved_by UUID,

    approved_at TIMESTAMPTZ,

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT chk_fee_concession_value
        CHECK (
            (concession_type = 'percentage'
                AND concession_value > 0
                AND concession_value <= 100)
            OR
            (concession_type = 'fixed_amount'
                AND concession_value > 0)
        ),

    CONSTRAINT chk_fee_concession_approval
        CHECK (
            (application_status = 'approved'
                AND approved_by IS NOT NULL
                AND approved_at IS NOT NULL)
            OR
            (application_status <> 'approved')
        ),

    CONSTRAINT chk_fee_concession_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_fee_concessions_tenant
    ON fee_concessions(tenant_id);

CREATE INDEX idx_fee_concessions_enrollment
    ON fee_concessions(enrollment_id);

CREATE INDEX idx_fee_concessions_assignment
    ON fee_concessions(student_fee_assignment_id);

CREATE INDEX idx_fee_concessions_status
    ON fee_concessions(application_status);