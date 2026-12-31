
-- ============================================
-- Migration 001: Create Schools Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.schools (

    -- Primary tenant identification
    tenant_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Unique school identification
    school_code VARCHAR(50) NOT NULL UNIQUE,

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

    -- Deletion consistency
    CONSTRAINT chk_schools_deletion_status
        CHECK (
            (is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL)
            OR
            (is_deleted = TRUE
                AND deleted_at IS NOT NULL)
        )

);

-- Index for school status
CREATE INDEX idx_schools_status
ON public.schools (status);

-- Index for deleted schools
CREATE INDEX idx_schools_is_deleted
ON public.schools (is_deleted)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 001
-- ============================================
