
-- ============================================
-- Migration 014: Create Students Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.students (

    -- Primary identification
    student_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_students_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Student admission identification
    admission_number VARCHAR(100) NOT NULL,

    -- Student personal information
    first_name VARCHAR(100) NOT NULL,
    middle_name VARCHAR(100),
    last_name VARCHAR(100),
    date_of_birth DATE,

    -- Gender information
    gender VARCHAR(30)
        CHECK (
            gender IS NULL
            OR gender IN (
                'male',
                'female',
                'other',
                'not_specified'
            )
        ),

    -- Optional blood group
    blood_group VARCHAR(5)
        CHECK (
            blood_group IS NULL
            OR blood_group IN (
                'A+',
                'A-',
                'B+',
                'B-',
                'AB+',
                'AB-',
                'O+',
                'O-'
            )
        ),

    -- Admission information
    admission_date DATE NOT NULL DEFAULT CURRENT_DATE,

    -- Student status
    student_status VARCHAR(30) NOT NULL DEFAULT 'active'
        CHECK (
            student_status IN (
                'active',
                'inactive',
                'withdrawn',
                'graduated'
            )
        ),

    -- Additional information
    notes TEXT,

    -- Creation and modification tracking
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_by UUID,

    -- Soft deletion
    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,
    deleted_by UUID,

    -- Admission number must be unique within a school,
    -- including soft-deleted student records.
    CONSTRAINT uq_students_tenant_admission_number
        UNIQUE (tenant_id, admission_number),

    -- Date of birth cannot be in the future.
    CONSTRAINT chk_students_date_of_birth
        CHECK (
            date_of_birth IS NULL
            OR date_of_birth <= CURRENT_DATE
        ),

    -- Admission date cannot be in the future.
    CONSTRAINT chk_students_admission_date
        CHECK (admission_date <= CURRENT_DATE),

    -- Deletion consistency
    CONSTRAINT chk_students_deletion_status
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
CREATE INDEX idx_students_tenant_id
ON public.students (tenant_id);

-- Student name lookup
CREATE INDEX idx_students_name
ON public.students (tenant_id, last_name, first_name);

-- Admission number lookup
CREATE INDEX idx_students_admission_number
ON public.students (tenant_id, admission_number);

-- Student status lookup
CREATE INDEX idx_students_status
ON public.students (tenant_id, student_status);

-- Admission date lookup
CREATE INDEX idx_students_admission_date
ON public.students (tenant_id, admission_date);

-- Recycle Bin lookup
CREATE INDEX idx_students_deleted
ON public.students (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 014
-- ============================================
