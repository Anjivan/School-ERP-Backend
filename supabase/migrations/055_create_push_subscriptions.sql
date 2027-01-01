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

    CONSTRAINT uq_push_subscription_endpoint
        UNIQUE (endpoint),

    CONSTRAINT chk_push_subscription_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_push_subscriptions_tenant
    ON push_subscriptions(tenant_id);

CREATE INDEX idx_push_subscriptions_user
    ON push_subscriptions(user_id);

CREATE INDEX idx_push_subscriptions_active
    ON push_subscriptions(tenant_id, user_id)
    WHERE subscription_status = 'active'
    AND is_deleted = FALSE;