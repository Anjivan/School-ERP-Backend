
CREATE TABLE push_subscriptions (
    subscription_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    user_id UUID NOT NULL
        REFERENCES user_accounts(user_id),

    user_role VARCHAR(30) NOT NULL
        CHECK (
            user_role IN (
                'admin',
                'teacher',
                'parent',
                'student'
            )
        ),

    endpoint TEXT NOT NULL,

    p256dh_key TEXT NOT NULL,

    auth_key TEXT NOT NULL,

    device_name VARCHAR(150),

    subscription_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            subscription_status IN (
                'active',
                'expired',
                'disabled'
            )
        ),

    subscribed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    last_used_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT uq_push_subscription_endpoint
        UNIQUE (tenant_id, endpoint),

    CONSTRAINT chk_push_subscription_deleted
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

-- Validate that the subscription user belongs to the same school.

CREATE OR REPLACE FUNCTION validate_push_subscription()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM school_memberships
        WHERE tenant_id = NEW.tenant_id
          AND user_id = NEW.user_id
    ) THEN
        RAISE EXCEPTION
            'Push subscription user must belong to the same school';
    END IF;

    IF NEW.deleted_by IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE tenant_id = NEW.tenant_id
             AND user_id = NEW.deleted_by
       ) THEN
        RAISE EXCEPTION
            'Deleted-by user must belong to the same school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_push_subscription
BEFORE INSERT OR UPDATE OF tenant_id, user_id, deleted_by
ON push_subscriptions
FOR EACH ROW
EXECUTE FUNCTION validate_push_subscription();

-- Indexes

CREATE INDEX idx_push_subscriptions_tenant
    ON push_subscriptions(tenant_id);

CREATE INDEX idx_push_subscriptions_user
    ON push_subscriptions(user_id);

CREATE INDEX idx_push_subscriptions_active
    ON push_subscriptions(tenant_id, user_id)
    WHERE subscription_status = 'active'
      AND is_deleted = FALSE;
