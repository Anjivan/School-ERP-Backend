
-- ============================================
-- Migration 028: Timetable Periods
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.timetable_periods (
    period_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    period_code VARCHAR(50) NOT NULL,
    period_name VARCHAR(100) NOT NULL,

    start_time TIME NOT NULL,
    end_time TIME NOT NULL,

    period_type VARCHAR(20) NOT NULL DEFAULT 'class'
        CHECK (
            period_type IN (
                'class',
                'break',
                'lunch',
                'assembly',
                'other'
            )
        ),

    display_order INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive')),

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

    CONSTRAINT uq_timetable_periods_tenant_code
        UNIQUE (tenant_id, period_code),

    CONSTRAINT chk_timetable_period_code
        CHECK (
            btrim(period_code) <> ''
            AND period_code = btrim(period_code)
        ),

    CONSTRAINT chk_timetable_period_name
        CHECK (btrim(period_name) <> ''),

    CONSTRAINT chk_timetable_period_times
        CHECK (end_time > start_time),

    CONSTRAINT chk_timetable_period_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_timetable_period_deletion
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
-- Indexes
-- ============================================

CREATE INDEX idx_timetable_periods_tenant
    ON public.timetable_periods (tenant_id);

CREATE INDEX idx_timetable_periods_display_order
    ON public.timetable_periods (tenant_id, display_order);

CREATE INDEX idx_timetable_periods_status
    ON public.timetable_periods (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_timetable_periods_timing
    ON public.timetable_periods (tenant_id, start_time, end_time)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_timetable_periods_deleted
    ON public.timetable_periods (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_timetable_periods_updated_at
BEFORE UPDATE ON public.timetable_periods
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.timetable_periods ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 028
-- ============================================
