
-- ============================================================
-- Migration 002: Create School Settings Table
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================

CREATE TABLE public.school_settings (

    -- Primary identification
    setting_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- One settings record per school
    tenant_id UUID NOT NULL UNIQUE,

    CONSTRAINT fk_school_settings_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Regional preferences
    timezone VARCHAR(100) NOT NULL DEFAULT 'Asia/Kolkata',
    currency VARCHAR(3) NOT NULL DEFAULT 'INR',
    date_format VARCHAR(20) NOT NULL DEFAULT 'DD-MM-YYYY',
    language VARCHAR(10) NOT NULL DEFAULT 'en',

    -- White-label branding
    app_name VARCHAR(150),
    short_name VARCHAR(50),
    logo_url TEXT,
    favicon_url TEXT,

    -- Theme colors
    primary_color VARCHAR(7),
    secondary_color VARCHAR(7),
    accent_color VARCHAR(7),

    -- Color format validation
    CONSTRAINT chk_school_settings_primary_color
        CHECK (
            primary_color IS NULL
            OR primary_color ~ '^#[0-9A-Fa-f]{6}$'
        ),

    CONSTRAINT chk_school_settings_secondary_color
        CHECK (
            secondary_color IS NULL
            OR secondary_color ~ '^#[0-9A-Fa-f]{6}$'
        ),

    CONSTRAINT chk_school_settings_accent_color
        CHECK (
            accent_color IS NULL
            OR accent_color ~ '^#[0-9A-Fa-f]{6}$'
        ),

    -- Regional format validation
    CONSTRAINT chk_school_settings_currency
        CHECK (currency ~ '^[A-Z]{3}$'),

    CONSTRAINT chk_school_settings_language
        CHECK (language ~ '^[a-z]{2,10}$'),

    CONSTRAINT chk_school_settings_date_format
        CHECK (
            date_format IN (
                'DD-MM-YYYY',
                'MM-DD-YYYY',
                'YYYY-MM-DD',
                'DD/MM/YYYY',
                'MM/DD/YYYY'
            )
        ),

    -- PWA configuration
    pwa_icon_192_url TEXT,
    pwa_icon_512_url TEXT,

    -- SEO configuration
    meta_description TEXT,

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Deletion consistency
    CONSTRAINT chk_school_settings_deletion_status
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

-- ============================================================
-- Indexes
-- ============================================================

CREATE INDEX idx_school_settings_deleted
    ON public.school_settings (deleted_at DESC)
    WHERE is_deleted = TRUE;

-- ============================================================
-- Automatic updated_at handling
-- Reuses the function created in Migration 001.
-- ============================================================

CREATE TRIGGER trg_school_settings_updated_at
BEFORE UPDATE ON public.school_settings
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================================
-- Row Level Security
-- Tenant access policies will be added in the security phase.
-- ============================================================

ALTER TABLE public.school_settings ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- End of Migration 002
-- ============================================================
