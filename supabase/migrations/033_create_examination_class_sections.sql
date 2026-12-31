
-- ============================================
-- Migration 033: Create Examination Class Sections
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examination_class_sections (

    -- Primary identification
    examination_class_section_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_examination_class_sections_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Examination relationship
    examination_id UUID NOT NULL,

    CONSTRAINT fk_examination_class_sections_exam
        FOREIGN KEY (examination_id)
        REFERENCES public.examinations(examination_id)
        ON DELETE RESTRICT,

    -- Class relationship
    class_id UUID NOT NULL,

    CONSTRAINT fk_examination_class_sections_class
        FOREIGN KEY (class_id)
        REFERENCES public.classes(class_id)
        ON DELETE RESTRICT,

    -- Section relationship
    section_id UUID NOT NULL,

    CONSTRAINT fk_examination_class_sections_section
        FOREIGN KEY (section_id)
        REFERENCES public.sections(section_id)
        ON DELETE RESTRICT,

    -- Participation status
    participation_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            participation_status IN (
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

    -- Prevent duplicate section participation
    CONSTRAINT uq_examination_class_sections
        UNIQUE (examination_id, section_id),

    -- Deletion consistency
    CONSTRAINT chk_examination_class_sections_deletion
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

CREATE OR REPLACE FUNCTION public.validate_examination_class_section()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    examination_tenant_id UUID;
    examination_year_id UUID;
    examination_deleted BOOLEAN;

    class_tenant_id UUID;
    class_deleted BOOLEAN;

    section_tenant_id UUID;
    section_class_id UUID;
    section_year_id UUID;
    section_deleted BOOLEAN;
BEGIN

    -- Validate examination
    SELECT tenant_id, academic_year_id, is_deleted
    INTO examination_tenant_id,
         examination_year_id,
         examination_deleted
    FROM public.examinations
    WHERE examination_id = NEW.examination_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Examination does not exist';
    END IF;

    IF examination_tenant_id <> NEW.tenant_id
        OR examination_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid examination for this school';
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
    INTO section_tenant_id,
         section_class_id,
         section_year_id,
         section_deleted
    FROM public.sections
    WHERE section_id = NEW.section_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Section does not exist';
    END IF;

    IF section_tenant_id <> NEW.tenant_id
        OR section_deleted = TRUE THEN
        RAISE EXCEPTION 'Invalid section for this school';
    END IF;

    IF section_class_id <> NEW.class_id THEN
        RAISE EXCEPTION 'Section does not belong to the selected class';
    END IF;

    IF section_year_id <> examination_year_id THEN
        RAISE EXCEPTION 'Section does not belong to the examination academic year';
    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_validate_examination_class_section
BEFORE INSERT OR UPDATE OF
    tenant_id,
    examination_id,
    class_id,
    section_id
ON public.examination_class_sections
FOR EACH ROW
EXECUTE FUNCTION public.validate_examination_class_section();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_examination_class_sections_tenant
ON public.examination_class_sections (tenant_id);

CREATE INDEX idx_examination_class_sections_exam
ON public.examination_class_sections (examination_id);

CREATE INDEX idx_examination_class_sections_class
ON public.examination_class_sections (class_id);

CREATE INDEX idx_examination_class_sections_section
ON public.examination_class_sections (section_id);

CREATE INDEX idx_examination_class_sections_status
ON public.examination_class_sections (tenant_id, participation_status);

CREATE INDEX idx_examination_class_sections_deleted
ON public.examination_class_sections (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 033
-- ============================================
