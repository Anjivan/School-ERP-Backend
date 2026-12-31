
-- ============================================
-- Migration 028: Create Timetable Periods
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.timetable_periods (

    -- Primary identification
    period_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_timetable_periods_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Period identification
    period_code VARCHAR(50) NOT NULL,
    period_name VARCHAR(100) NOT NULL,

    -- Period timing
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,

    -- Period classification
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

    -- Display ordering
    display_order INTEGER NOT NULL DEFAULT 0,

    -- Period status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN (
                'active',
                'inactive'
            )
        ),

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Unique period code within a school
    CONSTRAINT uq_timetable_periods_tenant_code
        UNIQUE (tenant_id, period_code),

    -- Validate period timing
    CONSTRAINT chk_timetable_period_times
        CHECK (end_time > start_time),

    -- Deletion consistency
    CONSTRAINT chk_timetable_periods_deletion_status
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
-- Indexes
-- ============================================

CREATE INDEX idx_timetable_periods_tenant_id
ON public.timetable_periods (tenant_id);

CREATE INDEX idx_timetable_periods_display_order
ON public.timetable_periods (tenant_id, display_order);

CREATE INDEX idx_timetable_periods_status
ON public.timetable_periods (tenant_id, status);

CREATE INDEX idx_timetable_periods_deleted
ON public.timetable_periods (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 028
-- ============================================
