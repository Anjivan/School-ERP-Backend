
-- ============================================
-- Migration 052: School Working Days
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.school_working_days (
    working_day_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    day_of_week SMALLINT NOT NULL
        CHECK (day_of_week BETWEEN 0 AND 6),

    is_working_day BOOLEAN NOT NULL DEFAULT TRUE,

    school_start_time TIME,

    school_end_time TIME,

    remarks TEXT,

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

    CONSTRAINT chk_school_working_hours
        CHECK (
            (
                school_start_time IS NULL
                AND school_end_time IS NULL
            )
            OR
            (
                school_start_time IS NOT NULL
                AND school_end_time IS NOT NULL
                AND school_end_time > school_start_time
            )
        ),

    CONSTRAINT chk_school_working_day_remarks
        CHECK (
            remarks IS NULL OR BTRIM(remarks) <> ''
        ),

    CONSTRAINT chk_school_working_day_deletion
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
-- One Active Configuration Per Weekday Per School
-- ============================================

CREATE UNIQUE INDEX uq_school_working_day_active
    ON public.school_working_days (tenant_id, day_of_week)
    WHERE is_deleted = FALSE;

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_school_working_days_tenant
    ON public.school_working_days (tenant_id);

CREATE INDEX idx_school_working_days_active
    ON public.school_working_days (tenant_id, day_of_week)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_school_working_days_deleted
    ON public.school_working_days (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_school_working_days_updated_at
BEFORE UPDATE ON public.school_working_days
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.school_working_days ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 052
-- ============================================
