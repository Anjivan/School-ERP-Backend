
-- ============================================
-- Migration 014: Create Students Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.students (
    student_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    admission_number VARCHAR(100) NOT NULL,

    first_name VARCHAR(100) NOT NULL,
    middle_name VARCHAR(100),
    last_name VARCHAR(100),

    date_of_birth DATE,

    gender VARCHAR(30),

    blood_group VARCHAR(5),

    admission_date DATE NOT NULL DEFAULT CURRENT_DATE,

    student_status VARCHAR(30) NOT NULL DEFAULT 'active',

    notes TEXT,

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

    CONSTRAINT chk_students_admission_number
        CHECK (btrim(admission_number) <> ''),

    CONSTRAINT chk_students_first_name
        CHECK (btrim(first_name) <> ''),

    CONSTRAINT chk_students_middle_name
        CHECK (
            middle_name IS NULL
            OR btrim(middle_name) <> ''
        ),

    CONSTRAINT chk_students_last_name
        CHECK (
            last_name IS NULL
            OR btrim(last_name) <> ''
        ),

    CONSTRAINT chk_students_gender
        CHECK (
            gender IS NULL
            OR gender IN (
                'male',
                'female',
                'other',
                'not_specified'
            )
        ),

    CONSTRAINT chk_students_blood_group
        CHECK (
            blood_group IS NULL
            OR blood_group IN (
                'A+', 'A-',
                'B+', 'B-',
                'AB+', 'AB-',
                'O+', 'O-'
            )
        ),

    CONSTRAINT chk_students_status
        CHECK (
            student_status IN (
                'active',
                'inactive',
                'withdrawn',
                'graduated'
            )
        ),

    CONSTRAINT chk_students_deletion_status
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

    -- Retain unique admission numbers after soft deletion.
    CONSTRAINT uq_students_tenant_admission_number
        UNIQUE (tenant_id, admission_number)
);

-- ============================================
-- Date Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_student_dates()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.date_of_birth IS NOT NULL
       AND NEW.date_of_birth > CURRENT_DATE THEN
        RAISE EXCEPTION 'Student date of birth cannot be in the future';
    END IF;

    IF NEW.admission_date > CURRENT_DATE THEN
        RAISE EXCEPTION 'Student admission date cannot be in the future';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_student_dates
BEFORE INSERT OR UPDATE OF date_of_birth, admission_date
ON public.students
FOR EACH ROW
EXECUTE FUNCTION public.validate_student_dates();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_students_tenant_id
    ON public.students (tenant_id);

CREATE INDEX idx_students_name
    ON public.students (tenant_id, last_name, first_name);

CREATE INDEX idx_students_admission_number
    ON public.students (tenant_id, admission_number);

CREATE INDEX idx_students_status
    ON public.students (tenant_id, student_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_students_admission_date
    ON public.students (tenant_id, admission_date);

CREATE INDEX idx_students_deleted
    ON public.students (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- Updated timestamp trigger
CREATE TRIGGER trg_students_updated_at
BEFORE UPDATE ON public.students
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- Enable Row Level Security
ALTER TABLE public.students ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 014
-- ============================================
