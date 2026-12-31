
-- ============================================
-- Migration 030: Create Timetable Entries
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.timetable_entries (

    -- Primary identification
    timetable_entry_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_timetable_entries_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Timetable relationship
    timetable_id UUID NOT NULL,

    CONSTRAINT fk_timetable_entries_timetable
        FOREIGN KEY (timetable_id)
        REFERENCES public.timetables(timetable_id)
        ON DELETE RESTRICT,

    -- Period relationship
    period_id UUID NOT NULL,

    CONSTRAINT fk_timetable_entries_period
        FOREIGN KEY (period_id)
        REFERENCES public.timetable_periods(period_id)
        ON DELETE RESTRICT,

    -- Teacher class-subject assignment
    teacher_assignment_id UUID NOT NULL,

    CONSTRAINT fk_timetable_entries_teacher_assignment
        FOREIGN KEY (teacher_assignment_id)
        REFERENCES public.teacher_class_subject_assignments(teacher_assignment_id)
        ON DELETE RESTRICT,

    -- Day of the week
    day_of_week VARCHAR(15) NOT NULL
        CHECK (
            day_of_week IN (
                'monday',
                'tuesday',
                'wednesday',
                'thursday',
                'friday',
                'saturday',
                'sunday'
            )
        ),

    -- Optional classroom information
    room_number VARCHAR(50),

    -- Entry status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN (
                'active',
                'inactive'
            )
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

    -- One entry per period per day in a timetable
    CONSTRAINT uq_timetable_entries_period
        UNIQUE (
            timetable_id,
            day_of_week,
            period_id
        ),

    -- Deletion consistency
    CONSTRAINT chk_timetable_entries_deletion_status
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

CREATE OR REPLACE FUNCTION public.validate_timetable_entry()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    timetable_tenant_id UUID;
    timetable_class_id UUID;
    timetable_section_id UUID;
    timetable_academic_year_id UUID;
    timetable_deleted BOOLEAN;

    period_tenant_id UUID;
    period_type_value VARCHAR(20);
    period_status_value VARCHAR(20);
    period_deleted BOOLEAN;

    assignment_tenant_id UUID;
    assignment_class_id UUID;
    assignment_section_id UUID;
    assignment_academic_year_id UUID;
    assignment_deleted BOOLEAN;
    assignment_status_value VARCHAR(20);
BEGIN

    -- Validate timetable
    SELECT
        tenant_id,
        class_id,
        section_id,
        academic_year_id,
        is_deleted
    INTO
        timetable_tenant_id,
        timetable_class_id,
        timetable_section_id,
        timetable_academic_year_id,
        timetable_deleted
    FROM public.timetables
    WHERE timetable_id = NEW.timetable_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Timetable does not exist';
    END IF;

    IF timetable_tenant_id <> NEW.tenant_id
        OR timetable_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid timetable for this school';
    END IF;

    -- Validate period
    SELECT
        tenant_id,
        period_type,
        status,
        is_deleted
    INTO
        period_tenant_id,
        period_type_value,
        period_status_value,
        period_deleted
    FROM public.timetable_periods
    WHERE period_id = NEW.period_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Timetable period does not exist';
    END IF;

    IF period_tenant_id <> NEW.tenant_id
        OR period_deleted = TRUE
        OR period_status_value <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive timetable period';
    END IF;

    IF period_type_value <> 'class' THEN
        RAISE EXCEPTION 'Only class periods can have subject assignments';
    END IF;

    -- Validate teacher assignment
    SELECT
        tenant_id,
        class_id,
        section_id,
        academic_year_id,
        is_deleted,
        assignment_status
    INTO
        assignment_tenant_id,
        assignment_class_id,
        assignment_section_id,
        assignment_academic_year_id,
        assignment_deleted,
        assignment_status_value
    FROM public.teacher_class_subject_assignments
    WHERE teacher_assignment_id = NEW.teacher_assignment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Teacher assignment does not exist';
    END IF;

    IF assignment_tenant_id <> NEW.tenant_id
        OR assignment_deleted = TRUE
        OR assignment_status_value <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive teacher assignment';
    END IF;

    -- Ensure assignment matches timetable class
    IF assignment_class_id <> timetable_class_id THEN
        RAISE EXCEPTION 'Teacher assignment belongs to another class';
    END IF;

    -- Ensure assignment matches timetable section
    IF assignment_section_id <> timetable_section_id THEN
        RAISE EXCEPTION 'Teacher assignment belongs to another section';
    END IF;

    -- Ensure assignment matches timetable academic year
    IF assignment_academic_year_id <> timetable_academic_year_id THEN
        RAISE EXCEPTION 'Teacher assignment belongs to another academic year';
    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_validate_timetable_entry
BEFORE INSERT OR UPDATE OF
    tenant_id,
    timetable_id,
    period_id,
    teacher_assignment_id
ON public.timetable_entries
FOR EACH ROW
EXECUTE FUNCTION public.validate_timetable_entry();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_timetable_entries_tenant_id
ON public.timetable_entries (tenant_id);

CREATE INDEX idx_timetable_entries_timetable_id
ON public.timetable_entries (timetable_id);

CREATE INDEX idx_timetable_entries_period_id
ON public.timetable_entries (period_id);

CREATE INDEX idx_timetable_entries_teacher_assignment_id
ON public.timetable_entries (teacher_assignment_id);

CREATE INDEX idx_timetable_entries_day
ON public.timetable_entries (tenant_id, day_of_week);

CREATE INDEX idx_timetable_entries_status
ON public.timetable_entries (tenant_id, status);

CREATE INDEX idx_timetable_entries_deleted
ON public.timetable_entries (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 030
-- ============================================
