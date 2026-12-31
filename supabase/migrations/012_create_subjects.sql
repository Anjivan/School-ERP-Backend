
-- ============================================
-- Migration 012: Create Subjects Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.subjects (

    -- Primary identification
    subject_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_subjects_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Subject identification
    subject_code VARCHAR(50) NOT NULL,
    subject_name VARCHAR(150) NOT NULL,

    -- Subject information
    description TEXT,

    -- Subject classification
    subject_type VARCHAR(30) NOT NULL DEFAULT 'regular'
        CHECK (
            subject_type IN (
                'regular',
                'language',
                'elective',
                'vocational',
                'co_curricular',
                'other'
            )
        ),

    -- Display ordering
    display_order INTEGER NOT NULL DEFAULT 0,

    -- Subject status
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'inactive')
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

    -- Prevent duplicate subject codes within a school,
    -- including soft-deleted subjects.
    CONSTRAINT uq_subjects_tenant_code
        UNIQUE (tenant_id, subject_code),

    -- Deletion consistency
    CONSTRAINT chk_subjects_deletion_status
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

-- Tenant lookup
CREATE INDEX idx_subjects_tenant_id
ON public.subjects (tenant_id);

-- Subject name lookup
CREATE INDEX idx_subjects_name
ON public.subjects (tenant_id, subject_name);

-- Subject type lookup
CREATE INDEX idx_subjects_type
ON public.subjects (tenant_id, subject_type);

-- Subject ordering
CREATE INDEX idx_subjects_display_order
ON public.subjects (tenant_id, display_order);

-- Subject status lookup
CREATE INDEX idx_subjects_status
ON public.subjects (tenant_id, status);

-- Recycle Bin lookup
CREATE INDEX idx_subjects_deleted
ON public.subjects (deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 012
-- ============================================
