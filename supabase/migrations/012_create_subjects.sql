
-- ============================================
-- Migration 012: Create Subjects Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.subjects (
    subject_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    subject_code VARCHAR(50) NOT NULL,
    subject_name VARCHAR(150) NOT NULL,

    description TEXT,

    subject_type VARCHAR(30) NOT NULL DEFAULT 'regular',

    display_order INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'active',

    -- Audit information
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_subjects_code_not_empty
        CHECK (btrim(subject_code) <> ''),

    CONSTRAINT chk_subjects_name_not_empty
        CHECK (btrim(subject_name) <> ''),

    CONSTRAINT chk_subjects_type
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

    CONSTRAINT chk_subjects_display_order
        CHECK (display_order >= 0),

    CONSTRAINT chk_subjects_status
        CHECK (status IN ('active', 'inactive')),

    CONSTRAINT chk_subjects_deletion_status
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
        ),

    -- Restore deleted subjects instead of duplicating codes.
    CONSTRAINT uq_subjects_tenant_code
        UNIQUE (tenant_id, subject_code)
);

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_subjects_tenant_id
    ON public.subjects (tenant_id);

CREATE INDEX idx_subjects_name
    ON public.subjects (tenant_id, subject_name);

CREATE INDEX idx_subjects_type
    ON public.subjects (tenant_id, subject_type);

CREATE INDEX idx_subjects_display_order
    ON public.subjects (tenant_id, display_order);

CREATE INDEX idx_subjects_status
    ON public.subjects (tenant_id, status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_subjects_deleted
    ON public.subjects (deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_subjects_updated_at
BEFORE UPDATE ON public.subjects
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.subjects ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 012
-- ============================================
