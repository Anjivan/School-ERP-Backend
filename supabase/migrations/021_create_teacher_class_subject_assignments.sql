
-- ============================================
-- Migration 021: Teacher Class Subject Assignments
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.teacher_class_subject_assignments (

    -- Primary identification
    teacher_assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_teacher_assignments_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Teacher relationship
    teacher_staff_id UUID NOT NULL,

    CONSTRAINT fk_teacher_assignments_staff
        FOREIGN KEY (teacher_staff_id)
        REFERENCES public.staff(staff_id)
        ON DELETE RESTRICT,

    -- Academic year relationship
    academic_year_id UUID NOT NULL,

    CONSTRAINT fk_teacher_assignments_academic_year
        FOREIGN KEY (academic_year_id)
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    -- Class relationship
    class_id UUID NOT NULL,

    CONSTRAINT fk_teacher_assignments_class
        FOREIGN KEY (class_id)
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    -- Section relationship
    section_id UUID NOT NULL,

    CONSTRAINT fk_teacher_assignments_section
        FOREIGN KEY (section_id)
        REFERENCES public.sections(section_id)
        ON DELETE RESTRICT,

    -- Subject relationship
    subject_id UUID NOT NULL,

    CONSTRAINT fk_teacher_assignments_subject
        FOREIGN KEY (subject_id)
        REFERENCES public.subjects(subject_id)
        ON DELETE RESTRICT,

    -- Assignment dates
    start_date DATE NOT NULL DEFAULT CURRENT_DATE,
    end_date DATE,

    -- Primary subject teacher
    is_class_teacher BOOLEAN NOT NULL DEFAULT FALSE,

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
    CONSTRAINT chk_teacher_assignment_dates
        CHECK (
            end_date IS NULL
            OR end_date >= start_date
        ),

    -- Deletion consistency
    CONSTRAINT chk_teacher_assignments_deletion_status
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

CREATE OR REPLACE FUNCTION public.validate_teacher_class_subject_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    staff_tenant_id UUID;
    staff_deleted BOOLEAN;
    staff_status_value VARCHAR(30);

    academic_tenant_id UUID;
    academic_deleted BOOLEAN;

    class_tenant_id UUID;
    class_deleted BOOLEAN;

    section_tenant_id UUID;
    section_class_id UUID;
    section_academic_year_id UUID;
    section_deleted BOOLEAN;

    subject_tenant_id UUID;
    subject_deleted BOOLEAN;
BEGIN

    -- Validate teacher staff record
    SELECT tenant_id, is_deleted, employment_status
    INTO staff_tenant_id, staff_deleted, staff_status_value
    FROM public.staff
    WHERE staff_id = NEW.teacher_staff_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Teacher staff record does not exist';
    END IF;

    IF staff_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION 'Teacher belongs to another school';
    END IF;

    IF staff_deleted = TRUE
        OR staff_status_value <> 'active' THEN
        RAISE EXCEPTION 'Only active staff members can receive teaching assignments';
    END IF;

    -- Validate academic year
    SELECT tenant_id, is_deleted
    INTO academic_tenant_id, academic_deleted
    FROM public.academic_years
    WHERE academic_year_id = NEW.academic_year_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Academic year does not exist';
    END IF;

    IF academic_tenant_id <> NEW.tenant_id
        OR academic_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid academic year for this school';
    END IF;

    -- Validate class
    SELECT tenant_id, is_deleted
    INTO class_tenant_id, class_deleted
    FROM public.classes
    WHERE class_id = NEW.class_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Class does not exist';
    END IF;

    IF class_tenant_id <> NEW.tenant_id
        OR class_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid class for this school';
    END IF;

    -- Validate section
    SELECT tenant_id, class_id, academic_year_id, is_deleted
    INTO section_tenant_id, section_class_id,
         section_academic_year_id, section_deleted
    FROM public.sections
    WHERE section_id = NEW.section_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Section does not exist';
    END IF;

    IF section_tenant_id <> NEW.tenant_id
        OR section_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid section for this school';
    END IF;

    IF section_class_id <> NEW.class_id
        OR section_academic_year_id <> NEW.academic_year_id THEN
        RAISE EXCEPTION 'Section does not match the selected class and academic year';
    END IF;

    -- Validate subject
    SELECT tenant_id, is_deleted
    INTO subject_tenant_id, subject_deleted
    FROM public.subjects
    WHERE subject_id = NEW.subject_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Subject does not exist';
    END IF;

    IF subject_tenant_id <> NEW.tenant_id
        OR subject_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid subject for this school';
    END IF;

    -- Ensure the subject is assigned to the selected class/year
    IF NOT EXISTS (
        SELECT 1
        FROM public.class_subjects
        WHERE tenant_id = NEW.tenant_id
          AND class_id = NEW.class_id
          AND subject_id = NEW.subject_id
          AND academic_year_id = NEW.academic_year_id
          AND status = 'active'
          AND is_deleted = FALSE
    ) THEN
        RAISE EXCEPTION 'Subject is not assigned to the selected class and academic year';
    END IF;

    RETURN NEW;

END;
$$;

-- Validate relationships before insertion or updates
CREATE TRIGGER trg_validate_teacher_class_subject_assignment
BEFORE INSERT OR UPDATE OF
    tenant_id,
    teacher_staff_id,
    academic_year_id,
    class_id,
    section_id,
    subject_id
ON public.teacher_class_subject_assignments
FOR EACH ROW
EXECUTE FUNCTION public.validate_teacher_class_subject_assignment();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_teacher_assignments_tenant_id
ON public.teacher_class_subject_assignments (tenant_id);

CREATE INDEX idx_teacher_assignments_staff_id
ON public.teacher_class_subject_assignments (teacher_staff_id);

CREATE INDEX idx_teacher_assignments_academic_year
ON public.teacher_class_subject_assignments (tenant_id, academic_year_id);

CREATE INDEX idx_teacher_assignments_class_section
ON public.teacher_class_subject_assignments (tenant_id, class_id, section_id);

CREATE INDEX idx_teacher_assignments_subject
ON public.teacher_class_subject_assignments (tenant_id, subject_id);

CREATE INDEX idx_teacher_assignments_status
ON public.teacher_class_subject_assignments (tenant_id, assignment_status);

CREATE INDEX idx_teacher_assignments_deleted
ON public.teacher_class_subject_assignments (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 021
-- ============================================
