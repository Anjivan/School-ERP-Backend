
CREATE TABLE public.timetable_entries (
    timetable_entry_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    timetable_id UUID NOT NULL
        REFERENCES public.timetables(timetable_id)
        ON DELETE RESTRICT,

    period_id UUID NOT NULL
        REFERENCES public.timetable_periods(period_id)
        ON DELETE RESTRICT,

    teacher_assignment_id UUID NOT NULL
        REFERENCES public.teacher_class_subject_assignments(teacher_assignment_id)
        ON DELETE RESTRICT,

    day_of_week VARCHAR(15) NOT NULL
        CHECK (
            day_of_week IN (
                'monday', 'tuesday', 'wednesday', 'thursday',
                'friday', 'saturday', 'sunday'
            )
        ),

    room_number VARCHAR(50),

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    CONSTRAINT uq_timetable_entries_period
        UNIQUE (timetable_id, day_of_week, period_id),

    CONSTRAINT chk_timetable_entries_deletion_status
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

CREATE OR REPLACE FUNCTION public.validate_timetable_entry()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_timetable_tenant UUID;
    v_timetable_class UUID;
    v_timetable_section UUID;
    v_timetable_year UUID;
    v_timetable_deleted BOOLEAN;
    v_effective_from DATE;
    v_effective_to DATE;

    v_period_tenant UUID;
    v_period_type VARCHAR(20);
    v_period_status VARCHAR(20);
    v_period_deleted BOOLEAN;
    v_period_start TIME;
    v_period_end TIME;

    v_assignment_tenant UUID;
    v_assignment_class UUID;
    v_assignment_section UUID;
    v_assignment_year UUID;
    v_assignment_deleted BOOLEAN;
    v_assignment_status VARCHAR(20);
    v_teacher_staff_id UUID;

    v_conflict BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Timetable entries cannot be permanently deleted';
    END IF;

    SELECT
        tenant_id, class_id, section_id, academic_year_id,
        is_deleted, effective_from, effective_to
    INTO
        v_timetable_tenant, v_timetable_class, v_timetable_section,
        v_timetable_year, v_timetable_deleted,
        v_effective_from, v_effective_to
    FROM public.timetables
    WHERE timetable_id = NEW.timetable_id;

    IF NOT FOUND
       OR v_timetable_tenant <> NEW.tenant_id
       OR v_timetable_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid timetable for this school';
    END IF;

    SELECT
        tenant_id, period_type, status, is_deleted,
        start_time, end_time
    INTO
        v_period_tenant, v_period_type, v_period_status,
        v_period_deleted, v_period_start, v_period_end
    FROM public.timetable_periods
    WHERE period_id = NEW.period_id;

    IF NOT FOUND
       OR v_period_tenant <> NEW.tenant_id
       OR v_period_deleted = TRUE
       OR v_period_status <> 'active'
       OR v_period_type <> 'class' THEN
        RAISE EXCEPTION 'Invalid or inactive class period';
    END IF;

    SELECT
        tenant_id, class_id, section_id, academic_year_id,
        is_deleted, assignment_status, teacher_staff_id
    INTO
        v_assignment_tenant, v_assignment_class,
        v_assignment_section, v_assignment_year,
        v_assignment_deleted, v_assignment_status,
        v_teacher_staff_id
    FROM public.teacher_class_subject_assignments
    WHERE teacher_assignment_id = NEW.teacher_assignment_id;

    IF NOT FOUND
       OR v_assignment_tenant <> NEW.tenant_id
       OR v_assignment_deleted = TRUE
       OR v_assignment_status <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive teacher assignment';
    END IF;

    IF v_assignment_class <> v_timetable_class
       OR v_assignment_section <> v_timetable_section
       OR v_assignment_year <> v_timetable_year THEN
        RAISE EXCEPTION
            'Teacher assignment does not match timetable class, section and academic year';
    END IF;

    IF NEW.is_deleted = FALSE AND NEW.status = 'active' THEN

        -- Serialize checks for the same teacher.
        PERFORM pg_advisory_xact_lock(
            hashtextextended(
                NEW.tenant_id::TEXT || ':timetable-teacher:' ||
                v_teacher_staff_id::TEXT,
                0
            )
        );

        -- Serialize checks for the same room when a room is supplied.
        IF NULLIF(TRIM(NEW.room_number), '') IS NOT NULL THEN
            PERFORM pg_advisory_xact_lock(
                hashtextextended(
                    NEW.tenant_id::TEXT || ':timetable-room:' ||
                    UPPER(TRIM(NEW.room_number)),
                    0
                )
            );
        END IF;

        -- A teacher cannot be assigned to overlapping periods
        -- on the same weekday in overlapping timetable date ranges.
        SELECT EXISTS (
            SELECT 1
            FROM public.timetable_entries te
            JOIN public.timetables tt
              ON tt.timetable_id = te.timetable_id
            JOIN public.timetable_periods tp
              ON tp.period_id = te.period_id
            JOIN public.teacher_class_subject_assignments ta
              ON ta.teacher_assignment_id = te.teacher_assignment_id
            WHERE te.tenant_id = NEW.tenant_id
              AND te.day_of_week = NEW.day_of_week
              AND te.status = 'active'
              AND te.is_deleted = FALSE
              AND tt.is_deleted = FALSE
              AND ta.is_deleted = FALSE
              AND ta.assignment_status = 'active'
              AND ta.teacher_staff_id = v_teacher_staff_id
              AND te.timetable_entry_id
                    IS DISTINCT FROM NEW.timetable_entry_id
              AND daterange(
                    tt.effective_from,
                    COALESCE(tt.effective_to + 1, 'infinity'::DATE),
                    '[)'
                  )
                  &&
                  daterange(
                    v_effective_from,
                    COALESCE(v_effective_to + 1, 'infinity'::DATE),
                    '[)'
                  )
              AND tp.start_time < v_period_end
              AND tp.end_time > v_period_start
        )
        INTO v_conflict;

        IF v_conflict THEN
            RAISE EXCEPTION
                'Teacher already has an overlapping timetable period on this weekday';
        END IF;

        -- A classroom cannot be used by two active entries
        -- at overlapping times in overlapping timetable date ranges.
        IF NULLIF(TRIM(NEW.room_number), '') IS NOT NULL THEN
            SELECT EXISTS (
                SELECT 1
                FROM public.timetable_entries te
                JOIN public.timetables tt
                  ON tt.timetable_id = te.timetable_id
                JOIN public.timetable_periods tp
                  ON tp.period_id = te.period_id
                WHERE te.tenant_id = NEW.tenant_id
                  AND te.day_of_week = NEW.day_of_week
                  AND te.status = 'active'
                  AND te.is_deleted = FALSE
                  AND tt.is_deleted = FALSE
                  AND te.timetable_entry_id
                        IS DISTINCT FROM NEW.timetable_entry_id
                  AND UPPER(TRIM(te.room_number)) =
                      UPPER(TRIM(NEW.room_number))
                  AND daterange(
                        tt.effective_from,
                        COALESCE(tt.effective_to + 1, 'infinity'::DATE),
                        '[)'
                      )
                      &&
                      daterange(
                        v_effective_from,
                        COALESCE(v_effective_to + 1, 'infinity'::DATE),
                        '[)'
                      )
                  AND tp.start_time < v_period_end
                  AND tp.end_time > v_period_start
            )
            INTO v_conflict;

            IF v_conflict THEN
                RAISE EXCEPTION
                    'Classroom already has an overlapping timetable period on this weekday';
            END IF;
        END IF;
    END IF;

    IF NEW.is_deleted = TRUE AND NEW.deleted_at IS NULL THEN
        RAISE EXCEPTION
            'Deleted timetable entries must record deleted_at';
    END IF;

    IF NEW.room_number IS NOT NULL THEN
        NEW.room_number := NULLIF(TRIM(NEW.room_number), '');
    END IF;

    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_timetable_entry
BEFORE INSERT OR UPDATE OR DELETE
ON public.timetable_entries
FOR EACH ROW
EXECUTE FUNCTION public.validate_timetable_entry();

CREATE INDEX idx_timetable_entries_tenant_id
    ON public.timetable_entries(tenant_id);

CREATE INDEX idx_timetable_entries_timetable_id
    ON public.timetable_entries(timetable_id);

CREATE INDEX idx_timetable_entries_period_id
    ON public.timetable_entries(period_id);

CREATE INDEX idx_timetable_entries_teacher_assignment_id
    ON public.timetable_entries(teacher_assignment_id);

CREATE INDEX idx_timetable_entries_day
    ON public.timetable_entries(tenant_id, day_of_week);

CREATE INDEX idx_timetable_entries_status
    ON public.timetable_entries(tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_timetable_entries_deleted
    ON public.timetable_entries(tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

ALTER TABLE public.timetable_entries
ENABLE ROW LEVEL SECURITY;
