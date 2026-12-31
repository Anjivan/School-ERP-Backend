
-- ============================================
-- Migration 034: Create Examination Subjects
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examination_subjects (

    -- Primary identification
    examination_subject_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_examination_subjects_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Examination class-section relationship
    examination_class_section_id UUID NOT NULL,

    CONSTRAINT fk_examination_subjects_class_section
        FOREIGN KEY (examination_class_section_id)
        REFERENCES public.examination_class_sections(examination_class_section_id)
        ON DELETE RESTRICT,

    -- Subject relationship
    subject_id UUID NOT NULL,

    CONSTRAINT fk_examination_subjects_subject
        FOREIGN KEY (subject_id)
        REFERENCES public.subjects(subject_id)
        ON DELETE RESTRICT,

    -- Examination format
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

    -- Marks configuration
    maximum_marks NUMERIC(7,2) NOT NULL,
    passing_marks NUMERIC(7,2) NOT NULL,

    -- Examination schedule
    examination_date DATE NOT NULL,
    start_time TIME,
    end_time TIME,

    -- Examination status
    examination_status VARCHAR(20) NOT NULL DEFAULT 'scheduled'
        CHECK (
            examination_status IN (
                'scheduled',
                'completed',
                'cancelled'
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

    -- Prevent duplicate subject assessment entries
    CONSTRAINT uq_examination_subject_assessment
        UNIQUE (
            examination_class_section_id,
            subject_id,
            assessment_type
        ),

    -- Marks validation
    CONSTRAINT chk_examination_subject_marks
        CHECK (
            maximum_marks > 0
            AND passing_marks >= 0
            AND passing_marks <= maximum_marks
        ),

    -- Time validation
    CONSTRAINT chk_examination_subject_times
        CHECK (
            start_time IS NULL
            OR end_time IS NULL
            OR end_time > start_time
        ),

    -- Deletion consistency
    CONSTRAINT chk_examination_subjects_deletion_status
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

CREATE OR REPLACE FUNCTION public.validate_examination_subject()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    class_section_tenant_id UUID;
    class_section_deleted BOOLEAN;

    subject_tenant_id UUID;
    subject_deleted BOOLEAN;
BEGIN

    -- Validate examination class-section
    SELECT tenant_id, is_deleted
    INTO class_section_tenant_id, class_section_deleted
    FROM public.examination_class_sections
    WHERE examination_class_section_id =
        NEW.examination_class_section_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Examination class-section does not exist';
    END IF;

    IF class_section_tenant_id <> NEW.tenant_id
        OR class_section_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid examination class-section';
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

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_validate_examination_subject
BEFORE INSERT OR UPDATE OF
    tenant_id,
    examination_class_section_id,
    subject_id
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
ON public.examination_subjects (tenant_id, examination_date);

CREATE INDEX idx_examination_subjects_status
ON public.examination_subjects (tenant_id, examination_status);

CREATE INDEX idx_examination_subjects_deleted
ON public.examination_subjects (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 034
-- ============================================
