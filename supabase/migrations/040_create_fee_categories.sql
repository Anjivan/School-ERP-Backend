-- =====================================================
-- Migration 040: Create Fee Categories
-- =====================================================

CREATE TABLE fee_categories (

    fee_category_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    category_code VARCHAR(50) NOT NULL,

    category_name VARCHAR(150) NOT NULL,

    description TEXT,

    category_type VARCHAR(30) NOT NULL DEFAULT 'other'
        CHECK (
            category_type IN (
                'admission',
                'tuition',
                'examination',
                'transport',
                'hostel',
                'library',
                'other'
            )
        ),

    is_recurring BOOLEAN NOT NULL DEFAULT FALSE,

    display_order INTEGER NOT NULL DEFAULT 0,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'inactive')
        ),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT uq_fee_category_code
        UNIQUE (tenant_id, category_code),

    CONSTRAINT chk_fee_category_deletion
        CHECK (
            (
                is_deleted = FALSE
                AND deleted_at IS NULL
            )
            OR
            (
                is_deleted = TRUE
                AND deleted_at IS NOT NULL
            )
        )

);


-- =====================================================
-- Indexes
-- =====================================================

CREATE INDEX idx_fee_categories_tenant
    ON fee_categories(tenant_id);

CREATE INDEX idx_fee_categories_type
    ON fee_categories(category_type);

CREATE INDEX idx_fee_categories_status
    ON fee_categories(status);

CREATE INDEX idx_fee_categories_deleted
    ON fee_categories(is_deleted);


-- =====================================================
-- End of Migration 040
-- =====================================================