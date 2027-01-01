
-- ============================================
-- Migration 018: Create Staff Table
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.staff (
    staff_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    -- Optional ERP login account
    user_id UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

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

    -- Address
    address TEXT,
    city VARCHAR(100),
    state VARCHAR(100),
    country VARCHAR(100) NOT NULL DEFAULT 'India',
    postal_code VARCHAR(20),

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

    -- Employee number remains reserved even after deletion.
    CONSTRAINT uq_staff_tenant_employee_number
        UNIQUE (tenant_id, employee_number),

    -- One ERP account per staff record in a school.
    CONSTRAINT uq_staff_tenant_user
        UNIQUE (tenant_id, user_id),

    CONSTRAINT chk_staff_employee_number
        CHECK (
            btrim(employee_number) <> ''
            AND employee_number = btrim(employee_number)
        ),

    CONSTRAINT chk_staff_first_name
        CHECK (btrim(first_name) <> ''),

    CONSTRAINT chk_staff_middle_name
        CHECK (
            middle_name IS NULL
            OR btrim(middle_name) <> ''
        ),

    CONSTRAINT chk_staff_last_name
        CHECK (
            last_name IS NULL
            OR btrim(last_name) <> ''
        ),

    CONSTRAINT chk_staff_phone
        CHECK (btrim(phone) <> ''),

    CONSTRAINT chk_staff_alternate_phone
        CHECK (
            alternate_phone IS NULL
            OR btrim(alternate_phone) <> ''
        ),

    CONSTRAINT chk_staff_email
        CHECK (
            email IS NULL
            OR (
                btrim(email) <> ''
                AND email = btrim(email)
                AND email ~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}$'
            )
        ),

    CONSTRAINT chk_staff_designation
        CHECK (btrim(designation) <> ''),

    CONSTRAINT chk_staff_country
        CHECK (btrim(country) <> ''),

    CONSTRAINT chk_staff_employment_dates
        CHECK (
            employment_end_date IS NULL
            OR employment_end_date >= joining_date
        ),

    CONSTRAINT chk_staff_deletion_status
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
-- Staff Validation
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_staff()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_user_status VARCHAR(30);
    v_user_deleted BOOLEAN;
    v_membership_status VARCHAR(30);
    v_membership_deleted BOOLEAN;
BEGIN
    -- Validate date fields using a trigger rather than
    -- CURRENT_DATE inside CHECK constraints.
    IF NEW.date_of_birth IS NOT NULL
       AND NEW.date_of_birth > CURRENT_DATE THEN
        RAISE EXCEPTION 'Date of birth cannot be in the future';
    END IF;

    IF NEW.joining_date > CURRENT_DATE THEN
        RAISE EXCEPTION 'Joining date cannot be in the future';
    END IF;

    IF NEW.user_id IS NOT NULL THEN

        SELECT account_status, is_deleted
        INTO v_user_status, v_user_deleted
        FROM public.user_accounts
        WHERE user_id = NEW.user_id
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Staff user account does not exist';
        END IF;

        IF v_user_deleted OR v_user_status <> 'active' THEN
            RAISE EXCEPTION 'Staff user account must be active';
        END IF;

        SELECT membership_status, is_deleted
        INTO v_membership_status, v_membership_deleted
        FROM public.school_memberships
        WHERE user_id = NEW.user_id
          AND tenant_id = NEW.tenant_id
        FOR SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Staff user must have a membership in this school';
        END IF;

        IF v_membership_deleted
           OR v_membership_status <> 'active' THEN
            RAISE EXCEPTION
                'Staff school membership must be active';
        END IF;

    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_staff
BEFORE INSERT OR UPDATE OF
    tenant_id,
    user_id,
    date_of_birth,
    joining_date
ON public.staff
FOR EACH ROW
EXECUTE FUNCTION public.validate_staff();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_staff_tenant_id
    ON public.staff (tenant_id);

CREATE INDEX idx_staff_name
    ON public.staff (tenant_id, last_name, first_name);

CREATE INDEX idx_staff_designation
    ON public.staff (tenant_id, designation);

CREATE INDEX idx_staff_employment_status
    ON public.staff (tenant_id, employment_status);

CREATE INDEX idx_staff_employment_type
    ON public.staff (tenant_id, employment_type);

CREATE INDEX idx_staff_user_id
    ON public.staff (user_id)
    WHERE user_id IS NOT NULL;

CREATE INDEX idx_staff_joining_date
    ON public.staff (tenant_id, joining_date);

CREATE INDEX idx_staff_deleted
    ON public.staff (tenant_id, deleted_at)
    WHERE is_deleted = TRUE;

-- ============================================
-- Updated Timestamp Trigger
-- ============================================

CREATE TRIGGER trg_staff_updated_at
BEFORE UPDATE ON public.staff
FOR EACH ROW
EXECUTE FUNCTION public.set_updated_at_timestamp();

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.staff ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.

-- ============================================
-- End of Migration 018
-- ============================================
