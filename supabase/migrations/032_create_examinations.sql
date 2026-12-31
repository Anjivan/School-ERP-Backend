
-- ============================================
-- Migration 032: Create Examinations
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.examinations (

    -- Primary identification
    examination_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_examinations_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Academic year relationship
    academic_year_id UUID NOT NULL,

    CONSTRAINT fk_examinations_academic_year
        FOREIGN KEY (academic_year_id)
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    -- Examination type relationship
    examination_type_id UUID NOT NULL,

    CONSTRAINT fk_examinations_type
        FOREIGN KEY (examination_type_id)
        REFERENCES public.examination_types(examination_type_id)
        ON DELETE RESTRICT,

    -- Examination information
    examination_code VARCHAR(50) NOT NULL,
    examination_name VARCHAR(150) NOT NULL,

    description TEXT,

    -- Examination schedule
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,

    -- Examination status
    examination_status VARCHAR(20) NOT NULL DEFAULT 'draft'
        CHECK (
            examination_status IN (
                'draft',
                'scheduled',
                'ongoing',
                'completed',
                'cancelled'
            )
        ),

    -- Result publication
    results_published BOOLEAN NOT NULL DEFAULT FALSE,
    results_published_at TIMESTAMPTZ,
    results_published_by UUID,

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

    -- Unique examination code per school
    CONSTRAINT uq_examinations_tenant_code
        UNIQUE (tenant_id, examination_code),

    -- Date validation
    CONSTRAINT chk_examinations_dates
        CHECK (end_date >= start_date),

    -- Result publication consistency
    CONSTRAINT chk_examinations_result_publication
        CHECK (
            (results_published = FALSE
                AND results_published_at IS NULL
                AND results_published_by IS NULL)
            OR
            (results_published = TRUE
                AND results_published_at IS NOT NULL
                AND results_published_by IS NOT NULL)
        ),

    -- Deletion consistency
    CONSTRAINT chk_examinations_deletion_status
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

CREATE OR REPLACE FUNCTION public.validate_examination()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    academic_tenant_id UUID;
    academic_deleted BOOLEAN;

    type_tenant_id UUID;
    type_deleted BOOLEAN;
    type_status_value VARCHAR(20);
BEGIN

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

    -- Validate examination type
    SELECT tenant_id, is_deleted, status
    INTO type_tenant_id, type_deleted, type_status_value
    FROM public.examination_types
    WHERE examination_type_id = NEW.examination_type_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Examination type does not exist';
    END IF;

    IF type_tenant_id <> NEW.tenant_id
        OR type_deleted = TRUE
        OR type_status_value <> 'active' THEN
        RAISE EXCEPTION 'Invalid or inactive examination type';
    END IF;

    RETURN NEW;

END;
$$;

CREATE TRIGGER trg_validate_examination
BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    examination_type_id
ON public.examinations
FOR EACH ROW
EXECUTE FUNCTION public.validate_examination();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_examinations_tenant_id
ON public.examinations (tenant_id);

CREATE INDEX idx_examinations_academic_year_id
ON public.examinations (academic_year_id);

CREATE INDEX idx_examinations_type_id
ON public.examinations (examination_type_id);

CREATE INDEX idx_examinations_start_date
ON public.examinations (tenant_id, start_date);

CREATE INDEX idx_examinations_status
ON public.examinations (tenant_id, examination_status);

CREATE INDEX idx_examinations_deleted
ON public.examinations (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 032
-- ============================================
