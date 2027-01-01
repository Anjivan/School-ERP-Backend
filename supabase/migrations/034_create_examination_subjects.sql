
-- ============================================
-- Migration 034: Examination Subjects
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examination_subjects (
    examination_subject_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    examination_class_section_id UUID NOT NULL
        REFERENCES public.examination_class_sections(examination_class_section_id)
        ON DELETE RESTRICT,

    subject_id UUID NOT NULL
        REFERENCES public.subjects(subject_id)
        ON DELETE RESTRICT,

    assessment_type VARCHAR(20) NOT NULL DEFAULT 'theory'
        CHECK (
            assessment_type IN (
                'theory',
                'practical',
                'oral',
                'project',
                'other'
            )
        ),

    maximum_marks NUMERIC(7,2) NOT NULL,
    passing_marks NUMERIC(7,2) NOT NULL,

    examination_date DATE NOT NULL,
    start_time TIME,
    end_time TIME,

    examination_status VARCHAR(20) NOT NULL DEFAULT 'scheduled'
        CHECK (
            examination_status IN (
                'scheduled',
                'completed',
                'cancelled'
            )
        ),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_examination_subject_assessment
        UNIQUE (
            examination_class_section_id,
            subject_id,
            assessment_type
        ),

    CONSTRAINT chk_examination_subject_marks
        CHECK (
            maximum_marks > 0
            AND passing_marks >= 0
            AND passing_marks <= maximum_marks
        ),

    CONSTRAINT chk_examination_subject_times
        CHECK (
            (start_time IS NULL AND end_time IS NULL)
            OR
            (
                start_time IS NOT NULL
                AND end_time IS NOT NULL
                AND end_time > start_time
            )
        ),

    CONSTRAINT chk_examination_subjects_deletion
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
-- Relationship and Schedule Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_examination_subject()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_tenant UUID;
    v_class UUID;
    v_exam_id UUID;
    v_section_deleted BOOLEAN;
    v_participation_status VARCHAR(20);

    v_exam_year UUID;
    v_exam_start DATE;
    v_exam_end DATE;
    v_exam_deleted BOOLEAN;

    v_subject_tenant UUID;
    v_subject_status VARCHAR(20);
    v_subject_deleted BOOLEAN;
BEGIN
    -- Validate examination class-section.
    SELECT
        tenant_id,
        class_id,
        examination_id,
        is_deleted,
        participation_status
    INTO
        v_tenant,
        v_class,
        v_exam_id,
        v_section_deleted,
        v_participation_status
    FROM public.examination_class_sections
    WHERE examination_class_section_id =
        NEW.examination_class_section_id
    FOR SHARE;

    IF NOT FOUND
        OR v_tenant <> NEW.tenant_id
        OR v_section_deleted
        OR v_participation_status <> 'active' THEN
        RAISE EXCEPTION
            'Invalid or inactive examination class-section';
    END IF;

    -- Validate examination and retrieve its academic year and dates.
    SELECT
        tenant_id,
        academic_year_id,
        start_date,
        end_date,
        is_deleted
    INTO
        v_tenant,
        v_exam_year,
        v_exam_start,
        v_exam_end,
        v_exam_deleted
    FROM public.examinations
    WHERE examination_id = v_exam_id
    FOR SHARE;

    IF NOT FOUND
        OR v_tenant <> NEW.tenant_id
        OR v_exam_deleted THEN
        RAISE EXCEPTION 'Invalid examination';
    END IF;

    IF NEW.examination_date < v_exam_start
        OR NEW.examination_date > v_exam_end THEN
        RAISE EXCEPTION
            'Subject examination date must fall within the examination dates';
    END IF;

    -- Validate subject.
    SELECT tenant_id, status, is_deleted
    INTO v_subject_tenant, v_subject_status, v_subject_deleted
    FROM public.subjects
    WHERE subject_id = NEW.subject_id
    FOR SHARE;

    IF NOT FOUND
        OR v_subject_tenant <> NEW.tenant_id
        OR v_subject_deleted
        OR v_subject_status <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive subject for this school';
    END IF;

    -- Ensure the subject is assigned to this class and academic year.
    PERFORM 1
    FROM public.class_subjects
    WHERE tenant_id = NEW.tenant_id
      AND class_id = v_class
      AND subject_id = NEW.subject_id
      AND academic_year_id = v_exam_year
      AND status = 'active'
      AND is_deleted = FALSE
    FOR SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Subject is not assigned to this class for the examination academic year';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_examination_subject
BEFORE INSERT OR UPDATE OF
    tenant_id,
    examination_class_section_id,
    subject_id,
    examination_date
ON public.examination_subjects
FOR EACH ROW
EXECUTE FUNCTION public.validate_examination_subject();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_examination_subjects_tenant
    ON public.examination_subjects (tenant_id);

CREATE INDEX idx_examination_subjects_class_section
    ON public.examination_subjects (examination_class_section_id);

CREATE INDEX idx_examination_subjects_subject
    ON public.examination_subjects (subject_id);

CREATE INDEX idx_examination_subjects_date
    ON public.examination_subjects (tenant_id, examination_date)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_examination_subjects_status
    ON public.examination_subjects (tenant_id, examination_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_examination_subjects_deleted
    ON public.examination_subjects (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_examination_subjects_updated_at
BEFORE UPDATE ON public.examination_subjects
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.examination_subjects ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 034
-- ============================================
