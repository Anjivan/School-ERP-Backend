
-- ============================================
-- Migration 043: Student Fee Assignments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.student_fee_assignments (
    student_fee_assignment_id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    enrollment_id UUID NOT NULL
        REFERENCES public.student_enrollments(enrollment_id)
        ON DELETE RESTRICT,

    fee_structure_id UUID NOT NULL
        REFERENCES public.fee_structures(fee_structure_id)
        ON DELETE RESTRICT,

    assigned_date DATE NOT NULL DEFAULT CURRENT_DATE,

    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            assignment_status IN ('active', 'inactive', 'cancelled')
        ),

    remarks TEXT,

    assigned_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_student_fee_assignment
        UNIQUE (enrollment_id, fee_structure_id),

    CONSTRAINT chk_student_fee_assignment_remarks
        CHECK (
            remarks IS NULL OR BTRIM(remarks) <> ''
        ),

    CONSTRAINT chk_student_fee_assignment_deletion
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

-- ============================================
-- Validate Student Fee Assignment Relationships
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_student_fee_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_enrollment_tenant UUID;
    v_enrollment_class UUID;
    v_enrollment_year UUID;
    v_enrollment_deleted BOOLEAN;
    v_enrollment_status VARCHAR(20);

    v_structure_tenant UUID;
    v_structure_class UUID;
    v_structure_year UUID;
    v_structure_deleted BOOLEAN;
    v_structure_status VARCHAR(20);
    v_effective_from DATE;
    v_effective_to DATE;
BEGIN
    SELECT
        tenant_id,
        class_id,
        academic_year_id,
        is_deleted,
        enrollment_status
    INTO
        v_enrollment_tenant,
        v_enrollment_class,
        v_enrollment_year,
        v_enrollment_deleted,
        v_enrollment_status
    FROM public.student_enrollments
    WHERE enrollment_id = NEW.enrollment_id
    FOR SHARE;

    IF NOT FOUND
        OR v_enrollment_deleted
        OR v_enrollment_status NOT IN ('active', 'promoted') THEN
        RAISE EXCEPTION
            'Invalid or inactive student enrollment';
    END IF;

    SELECT
        tenant_id,
        class_id,
        academic_year_id,
        is_deleted,
        structure_status,
        effective_from,
        effective_to
    INTO
        v_structure_tenant,
        v_structure_class,
        v_structure_year,
        v_structure_deleted,
        v_structure_status,
        v_effective_from,
        v_effective_to
    FROM public.fee_structures
    WHERE fee_structure_id = NEW.fee_structure_id
    FOR SHARE;

    IF NOT FOUND
        OR v_structure_deleted
        OR v_structure_status <> 'active' THEN
        RAISE EXCEPTION
            'Fee structure must be active and not deleted';
    END IF;

    IF NEW.tenant_id <> v_enrollment_tenant
        OR NEW.tenant_id <> v_structure_tenant THEN
        RAISE EXCEPTION
            'Student enrollment and fee structure must belong to the same school';
    END IF;

    IF v_enrollment_class <> v_structure_class
        OR v_enrollment_year <> v_structure_year THEN
        RAISE EXCEPTION
            'Fee structure does not match the enrollment class and academic year';
    END IF;

    IF v_effective_from IS NOT NULL
        AND NEW.assigned_date < v_effective_from THEN
        RAISE EXCEPTION
            'Fee assignment date is before the fee structure effective date';
    END IF;

    IF v_effective_to IS NOT NULL
        AND NEW.assigned_date > v_effective_to THEN
        RAISE EXCEPTION
            'Fee assignment date is after the fee structure effective date';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_student_fee_assignment
BEFORE INSERT OR UPDATE OF
    tenant_id,
    enrollment_id,
    fee_structure_id,
    assigned_date
ON public.student_fee_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_student_fee_assignment();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_student_fee_assignments_tenant
    ON public.student_fee_assignments (tenant_id);

CREATE INDEX idx_student_fee_assignments_enrollment
    ON public.student_fee_assignments (enrollment_id);

CREATE INDEX idx_student_fee_assignments_structure
    ON public.student_fee_assignments (fee_structure_id);

CREATE INDEX idx_student_fee_assignments_status
    ON public.student_fee_assignments (tenant_id, assignment_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_student_fee_assignments_deleted
    ON public.student_fee_assignments (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_student_fee_assignments_updated_at
BEFORE UPDATE ON public.student_fee_assignments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.student_fee_assignments ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 043
-- ============================================
