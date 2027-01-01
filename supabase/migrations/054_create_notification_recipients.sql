CREATE TABLE notification_recipients (
    recipient_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    notification_id UUID NOT NULL
        REFERENCES notifications(notification_id),

    user_id UUID NOT NULL
        REFERENCES user_accounts(user_id),

    delivery_status VARCHAR(20) NOT NULL DEFAULT 'pending'
        CHECK (
            delivery_status IN (
                'pending',
                'delivered',
                'failed'
            )
        ),

    is_read BOOLEAN NOT NULL DEFAULT FALSE,

    read_at TIMESTAMPTZ,

    delivered_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    CONSTRAINT uq_notification_recipient
        UNIQUE (notification_id, user_id),

    CONSTRAINT chk_notification_read_status
        CHECK (
            (is_read = FALSE AND read_at IS NULL)
            OR
            (is_read = TRUE AND read_at IS NOT NULL)
        ),

    CONSTRAINT chk_notification_deleted
        CHECK (
            (is_deleted = FALSE AND deleted_at IS NULL)
            OR
            (is_deleted = TRUE AND deleted_at IS NOT NULL)
        )
);

CREATE INDEX idx_notification_recipients_tenant
    ON notification_recipients(tenant_id);

CREATE INDEX idx_notification_recipients_user
    ON notification_recipients(user_id);

CREATE INDEX idx_notification_recipients_unread
    ON notification_recipients(tenant_id, user_id, is_read)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_notification_recipients_notification
    ON notification_recipients(notification_id);