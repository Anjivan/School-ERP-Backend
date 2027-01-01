
-- ============================================
-- Migration 020: Staff Department Assignments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_department_assignments (
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    staff_id UUID NOT NULL
        REFERENCES public.staff(staff_id)
        ON DELETE RESTRICT,

    department_id UUID NOT NULL
        REFERENCES public.departments(department_id)
        ON DELETE RESTRICT,

    is_department_head BOOLEAN NOT NULL DEFAULT FALSE,

    start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    end_date DATE,

    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            assignment_status IN (
                'active',
                'inactive',
                'completed'
            )
        ),

    remarks TEXT,

    -- Audit information
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_staff_department_assignment_dates
        CHECK (
            end_date IS NULL
            OR end_date >= start_date
        ),

    CONSTRAINT chk_staff_department_assignment_deletion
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
-- Relationship Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_staff_department_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_staff_tenant_id UUID;
    v_staff_deleted BOOLEAN;
    v_staff_status VARCHAR(30);

    v_department_tenant_id UUID;
    v_department_deleted BOOLEAN;
    v_department_status VARCHAR(20);
BEGIN
    SELECT tenant_id, is_deleted, employment_status
    INTO v_staff_tenant_id, v_staff_deleted, v_staff_status
    FROM public.staff
    WHERE staff_id = NEW.staff_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Staff record does not exist';
    END IF;

    IF v_staff_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Staff member belongs to another school';
    END IF;

    IF v_staff_deleted OR v_staff_status <> 'active' THEN
        RAISE EXCEPTION 'Staff member must be active and not deleted';
    END IF;

    SELECT tenant_id, is_deleted, status
    INTO v_department_tenant_id, v_department_deleted, v_department_status
    FROM public.departments
    WHERE department_id = NEW.department_id
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Department does not exist';
    END IF;

    IF v_department_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Department belongs to another school';
    END IF;

    IF v_department_deleted OR v_department_status <> 'active' THEN
        RAISE EXCEPTION 'Department must be active and not deleted';
    END IF;

    IF NEW.end_date IS NOT NULL AND NEW.end_date < NEW.start_date THEN
        RAISE EXCEPTION 'Assignment end date cannot precede start date';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_staff_department_assignment
BEFORE INSERT OR UPDATE OF
    tenant_id,
    staff_id,
    department_id,
    start_date,
    end_date
ON public.staff_department_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_staff_department_assignment();

-- ============================================
-- Prevent Duplicate Active Assignments
-- ============================================

CREATE UNIQUE INDEX uq_staff_department_active_assignment
ON public.staff_department_assignments (
    tenant_id,
    staff_id,
    department_id
)
WHERE is_deleted = FALSE
  AND assignment_status = 'active';

-- One active department head per department.
CREATE UNIQUE INDEX uq_staff_department_active_head
ON public.staff_department_assignments (tenant_id, department_id)
WHERE is_department_head = TRUE
  AND is_deleted = FALSE
  AND assignment_status = 'active';

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_staff_department_assignments_tenant
    ON public.staff_department_assignments (tenant_id);

CREATE INDEX idx_staff_department_assignments_staff
    ON public.staff_department_assignments (staff_id);

CREATE INDEX idx_staff_department_assignments_department
    ON public.staff_department_assignments (department_id);

CREATE INDEX idx_staff_department_assignments_status
    ON public.staff_department_assignments (tenant_id, assignment_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_staff_department_assignments_dates
    ON public.staff_department_assignments (tenant_id, start_date, end_date);

CREATE INDEX idx_staff_department_assignments_deleted
    ON public.staff_department_assignments (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_staff_department_assignments_updated_at
BEFORE UPDATE ON public.staff_department_assignments
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.staff_department_assignments ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 020
-- ============================================
