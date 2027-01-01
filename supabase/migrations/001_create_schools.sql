
-- ============================================================
-- Migration 001: Create Schools Table
-- Vision Reality — Multi-Tenant White-Label School ERP
-- ============================================================

CREATE TABLE public.schools (

    -- Primary tenant identification
    tenant_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Unique school identification
    school_code VARCHAR(50) NOT NULL,

    -- School information
    school_name VARCHAR(255) NOT NULL,
    email VARCHAR(255),
    phone VARCHAR(20),

    -- Address information
    address TEXT,
    city VARCHAR(100),
    state VARCHAR(100),
    country VARCHAR(100) NOT NULL DEFAULT 'India',

    -- School status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'inactive', 'suspended')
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

    -- School code validation
    CONSTRAINT chk_schools_school_code
        CHECK (
            school_code = UPPER(BTRIM(school_code))
            AND BTRIM(school_code) <> ''
        ),

    -- School name validation
    CONSTRAINT chk_schools_school_name
        CHECK (BTRIM(school_name) <> ''),

    -- Country validation
    CONSTRAINT chk_schools_country
        CHECK (BTRIM(country) <> ''),

    -- Deletion consistency
    CONSTRAINT chk_schools_deletion_status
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
        ),

    -- School code remains globally unique, including deleted schools
    CONSTRAINT uq_schools_school_code
        UNIQUE (school_code)
);

-- ============================================================
-- Indexes
-- ============================================================

CREATE INDEX idx_schools_active_status
    ON public.schools (status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_schools_deleted
    ON public.schools (deleted_at DESC)
    WHERE is_deleted = TRUE;

CREATE INDEX idx_schools_created_at
    ON public.schools (created_at DESC);

-- ============================================================
-- Automatic updated_at handling
-- This function can also be reused by later migrations.
-- ============================================================

CREATE OR REPLACE FUNCTION public.set_updated_at_timestamp()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_schools_updated_at
BEFORE UPDATE ON public.schools
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================================
-- Row Level Security
-- Policies will be added after tenant membership and
-- platform administrator structures are available.
-- ============================================================

ALTER TABLE public.schools ENABLE ROW LEVEL SECURITY;

-- ============================================================
-- End of Migration 001
-- ============================================================
