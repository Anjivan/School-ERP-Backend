
CREATE TABLE public.examination_grades (
    examination_grade_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    examination_id UUID NOT NULL
        REFERENCES public.examinations(examination_id)
        ON DELETE RESTRICT,

    grade_code VARCHAR(20) NOT NULL,
    grade_name VARCHAR(100) NOT NULL,

    minimum_percentage NUMERIC(5,2) NOT NULL,
    maximum_percentage NUMERIC(5,2) NOT NULL,

    grade_point NUMERIC(5,2),
    description TEXT,

    display_order INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_examination_grade_code
        CHECK (length(trim(grade_code)) > 0),

    CONSTRAINT chk_examination_grade_name
        CHECK (length(trim(grade_name)) > 0),

    CONSTRAINT chk_examination_grade_percentage
        CHECK (
            minimum_percentage >= 0
            AND maximum_percentage <= 100
            AND minimum_percentage <= maximum_percentage
        ),

    CONSTRAINT chk_examination_grade_point
        CHECK (grade_point IS NULL OR grade_point >= 0),

    CONSTRAINT chk_examination_grade_deletion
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

CREATE UNIQUE INDEX uq_examination_grade_code
    ON public.examination_grades (
        tenant_id,
        examination_id,
        UPPER(TRIM(grade_code))
    )
    WHERE is_deleted = FALSE;

CREATE OR REPLACE FUNCTION public.validate_examination_grade()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_exam_tenant UUID;
    v_exam_deleted BOOLEAN;
    v_overlap BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Examination grade records cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.examination_id IS DISTINCT FROM OLD.examination_id
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Grade tenant, examination and creation time are immutable';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Use the authorized restore workflow to restore a grade';
        END IF;
    END IF;

    -- Lock the examination row to serialize concurrent grade changes.
    SELECT tenant_id, is_deleted
    INTO v_exam_tenant, v_exam_deleted
    FROM public.examinations
    WHERE examination_id = NEW.examination_id
    FOR UPDATE;

    IF NOT FOUND
       OR v_exam_tenant <> NEW.tenant_id
       OR v_exam_deleted = TRUE THEN
        RAISE EXCEPTION
            'Grade must belong to a valid, non-deleted examination in the same school';
    END IF;

    IF NEW.is_deleted = FALSE AND NEW.status = 'active' THEN

        SELECT EXISTS (
            SELECT 1
            FROM public.examination_grades eg
            WHERE eg.tenant_id = NEW.tenant_id
              AND eg.examination_id = NEW.examination_id
              AND eg.is_deleted = FALSE
              AND eg.status = 'active'
              AND eg.examination_grade_id
                    IS DISTINCT FROM NEW.examination_grade_id
              AND NEW.minimum_percentage <= eg.maximum_percentage
              AND NEW.maximum_percentage >= eg.minimum_percentage
        )
        INTO v_overlap;

        IF v_overlap THEN
            RAISE EXCEPTION
                'Active examination grade percentage ranges cannot overlap';
        END IF;
    END IF;

    IF NEW.is_deleted = TRUE
       AND (
           NEW.deleted_at IS NULL
           OR NEW.deleted_by IS NULL
       ) THEN
        RAISE EXCEPTION
            'Deleted grades must record deletion time and user';
    END IF;

    NEW.grade_code := UPPER(TRIM(NEW.grade_code));
    NEW.grade_name := TRIM(NEW.grade_name);
    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_examination_grade
BEFORE INSERT OR UPDATE OR DELETE
ON public.examination_grades
FOR EACH ROW
EXECUTE FUNCTION public.validate_examination_grade();

CREATE INDEX idx_examination_grades_tenant
    ON public.examination_grades(tenant_id);

CREATE INDEX idx_examination_grades_examination
    ON public.examination_grades(examination_id);

CREATE INDEX idx_examination_grades_status
    ON public.examination_grades(tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_examination_grades_deleted
    ON public.examination_grades(tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

ALTER TABLE public.examination_grades
ENABLE ROW LEVEL SECURITY;
