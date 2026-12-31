
-- ============================================
-- Migration 018: Create Staff Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff (

    -- Primary identification
    staff_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Tenant relationship
    tenant_id UUID NOT NULL,

    CONSTRAINT fk_staff_tenant
        FOREIGN KEY (tenant_id)
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Optional ERP user account
    user_id UUID,

    CONSTRAINT fk_staff_user
        FOREIGN KEY (user_id)
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    -- Employee identification
    employee_number VARCHAR(100) NOT NULL,

    -- Personal information
    first_name VARCHAR(100) NOT NULL,
    middle_name VARCHAR(100),
    last_name VARCHAR(100),
    date_of_birth DATE,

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

    -- Contact information
    phone VARCHAR(20) NOT NULL,
    alternate_phone VARCHAR(20),
    email VARCHAR(255),

    -- Employment information
    designation VARCHAR(150) NOT NULL,

    employment_type VARCHAR(30) NOT NULL DEFAULT 'permanent'
        CHECK (
            employment_type IN (
                'permanent',
                'temporary',
                'contract',
                'part_time',
                'visiting'
            )
        ),

    joining_date DATE NOT NULL,

    employment_end_date DATE,

    -- Employment status
    employment_status VARCHAR(30) NOT NULL DEFAULT 'active'
        CHECK (
            employment_status IN (
                'active',
                'inactive',
                'resigned',
                'terminated',
                'retired'
            )
        ),

    -- Additional information
    address TEXT,
    city VARCHAR(100),
    state VARCHAR(100),
    country VARCHAR(100) NOT NULL DEFAULT 'India',
    postal_code VARCHAR(20),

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

    -- Employee number must be unique within a school,
    -- including soft-deleted records.
    CONSTRAINT uq_staff_tenant_employee_number
        UNIQUE (tenant_id, employee_number),

    -- One ERP account can represent one staff record
    -- within a particular school.
    CONSTRAINT uq_staff_tenant_user
        UNIQUE (tenant_id, user_id),

    -- Date of birth validation
    CONSTRAINT chk_staff_date_of_birth
        CHECK (
            date_of_birth IS NULL
            OR date_of_birth <= CURRENT_DATE
        ),

    -- Employment date validation
    CONSTRAINT chk_staff_employment_dates
        CHECK (
            employment_end_date IS NULL
            OR employment_end_date >= joining_date
        ),

    -- Joining date validation
    CONSTRAINT chk_staff_joining_date
        CHECK (joining_date <= CURRENT_DATE),

    -- Deletion consistency
    CONSTRAINT chk_staff_deletion_status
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
CREATE INDEX idx_staff_tenant_id
ON public.staff (tenant_id);

-- Employee number lookup
CREATE INDEX idx_staff_employee_number
ON public.staff (tenant_id, employee_number);

-- Staff name lookup
CREATE INDEX idx_staff_name
ON public.staff (tenant_id, last_name, first_name);

-- Designation lookup
CREATE INDEX idx_staff_designation
ON public.staff (tenant_id, designation);

-- Employment status lookup
CREATE INDEX idx_staff_employment_status
ON public.staff (tenant_id, employment_status);

-- Employment type lookup
CREATE INDEX idx_staff_employment_type
ON public.staff (tenant_id, employment_type);

-- ERP user account lookup
CREATE INDEX idx_staff_user_id
ON public.staff (user_id)
WHERE user_id IS NOT NULL;

-- Joining date lookup
CREATE INDEX idx_staff_joining_date
ON public.staff (tenant_id, joining_date);

-- Recycle Bin lookup
CREATE INDEX idx_staff_deleted
ON public.staff (tenant_id, deleted_at)
WHERE is_deleted = TRUE;

-- ============================================
-- End of Migration 018
-- ============================================
