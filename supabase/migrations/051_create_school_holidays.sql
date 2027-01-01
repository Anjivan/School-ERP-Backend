
-- ============================================
-- Migration 051: School Holidays
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.school_holidays (
    holiday_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    academic_year_id UUID
        REFERENCES public.academic_years(academic_year_id)
        ON DELETE RESTRICT,

    holiday_name VARCHAR(150) NOT NULL,

    holiday_description TEXT,

    holiday_type VARCHAR(30) NOT NULL DEFAULT 'other'
        CHECK (
            holiday_type IN (
                'public',
                'festival',
                'vacation',
                'special',
                'other'
            )
        ),

    start_date DATE NOT NULL,

    end_date DATE NOT NULL,

    is_recurring BOOLEAN NOT NULL DEFAULT FALSE,

    holiday_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            holiday_status IN ('active', 'cancelled')
        ),

    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_school_holiday_name
        CHECK (BTRIM(holiday_name) <> ''),

    CONSTRAINT chk_school_holiday_description
        CHECK (
            holiday_description IS NULL
            OR BTRIM(holiday_description) <> ''
        ),

    CONSTRAINT chk_school_holiday_dates
        CHECK (end_date >= start_date),

    CONSTRAINT chk_school_holiday_deletion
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
-- Validate Academic Year Ownership
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_school_holiday()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_academic_tenant UUID;
    v_academic_deleted BOOLEAN;
    v_academic_start DATE;
    v_academic_end DATE;
BEGIN
    IF NEW.academic_year_id IS NOT NULL THEN

        SELECT
            tenant_id,
            is_deleted,
            start_date,
            end_date
        INTO
            v_academic_tenant,
            v_academic_deleted,
            v_academic_start,
            v_academic_end
        FROM public.academic_years
        WHERE academic_year_id = NEW.academic_year_id
        FOR SHARE;

        IF NOT FOUND
            OR v_academic_deleted
            OR v_academic_tenant <> NEW.tenant_id THEN
            RAISE EXCEPTION
                'Invalid or deleted academic year for this school';
        END IF;

        IF NEW.start_date < v_academic_start
            OR NEW.end_date > v_academic_end THEN
            RAISE EXCEPTION
                'Holiday dates must fall within the selected academic year';
        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_school_holiday
BEFORE INSERT OR UPDATE OF
    tenant_id,
    academic_year_id,
    start_date,
    end_date
ON public.school_holidays
FOR EACH ROW
EXECUTE FUNCTION public.validate_school_holiday();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_school_holidays_tenant
    ON public.school_holidays (tenant_id);

CREATE INDEX idx_school_holidays_dates
    ON public.school_holidays (
        tenant_id,
        start_date,
        end_date
    )
    WHERE is_deleted = FALSE;

CREATE INDEX idx_school_holidays_academic_year
    ON public.school_holidays (academic_year_id)
    WHERE academic_year_id IS NOT NULL;

CREATE INDEX idx_school_holidays_status
    ON public.school_holidays (
        tenant_id,
        holiday_status
    )
    WHERE is_deleted = FALSE;

CREATE INDEX idx_school_holidays_deleted
    ON public.school_holidays (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_school_holidays_updated_at
BEFORE UPDATE ON public.school_holidays
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.school_holidays ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 051
-- ============================================
