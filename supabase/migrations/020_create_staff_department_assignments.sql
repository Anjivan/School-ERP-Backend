
-- ============================================
-- Migration 020: Create Staff Department Assignments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff_department_assignments (

    -- Primary identification
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_staff_department_assignments_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Staff relationship
    staff_id UUID NOT NULL,

    CONSTRAINT fk_staff_department_assignments_staff
        FOREIGN KEY (staff_id)
        REFERENCES public.staff(staff_id)
        ON DELETE RESTRICT,

    -- Department relationship
    department_id UUID NOT NULL,

    CONSTRAINT fk_staff_department_assignments_department
        FOREIGN KEY (department_id)
        REFERENCES public.departments(department_id)
        ON DELETE RESTRICT,

    -- Department responsibility
    is_department_head BOOLEAN NOT NULL DEFAULT FALSE,

    -- Assignment dates
    start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    end_date DATE,

    -- Assignment status
    assignment_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            assignment_status IN ('active', 'inactive', 'completed')
        ),

    -- Additional remarks
    remarks TEXT,

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Date validation
    CONSTRAINT chk_staff_department_assignment_dates
        CHECK (
            end_date IS NULL
            OR end_date >= start_date
        ),

    -- Deletion consistency
    CONSTRAINT chk_staff_department_assignments_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- ============================================
-- Tenant and Relationship Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_staff_department_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    staff_tenant_id UUID;
    staff_deleted BOOLEAN;

    department_tenant_id UUID;
    department_deleted BOOLEAN;
BEGIN

    -- Validate staff ownership
    SELECT tenant_id, is_deleted
    INTO staff_tenant_id, staff_deleted
    FROM public.staff
    WHERE staff_id = NEW.staff_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Staff record does not exist';
    END IF;

    IF staff_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Staff member belongs to another school';
    END IF;

    IF staff_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot assign a deleted staff member';
    END IF;

    -- Validate department ownership
    SELECT tenant_id, is_deleted
    INTO department_tenant_id, department_deleted
    FROM public.departments
    WHERE department_id = NEW.department_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Department does not exist';
    END IF;

    IF department_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Department belongs to another school';
    END IF;

    IF department_deleted = TRUE THEN
        RAISE EXCEPTION 'Cannot assign staff to a deleted department';
    END IF;

    RETURN NEW;

END;
$$;

-- Validate relationships before insertion or updates
CREATE TRIGGER trg_validate_staff_department_assignment
BEFORE INSERT OR UPDATE OF tenant_id, staff_id, department_id
ON public.staff_department_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_staff_department_assignment();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_staff_department_assignments_tenant_id
ON public.staff_department_assignments (tenant_id);

CREATE INDEX idx_staff_department_assignments_staff_id
ON public.staff_department_assignments (staff_id);

CREATE INDEX idx_staff_department_assignments_department_id
ON public.staff_department_assignments (department_id);

CREATE INDEX idx_staff_department_assignments_status
ON public.staff_department_assignments (tenant_id, assignment_status);

CREATE INDEX idx_staff_department_assignments_deleted
ON public.staff_department_assignments (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 020
-- ============================================
