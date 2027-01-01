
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
            delivery_status IN ('pending', 'delivered', 'failed')
        ),

    is_read BOOLEAN NOT NULL DEFAULT FALSE,

    read_at TIMESTAMPTZ,

    delivered_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT uq_notification_recipient
        UNIQUE (notification_id, user_id),

    CONSTRAINT chk_notification_read_status
        CHECK (
            (is_read = FALSE AND read_at IS NULL)
            OR
            (is_read = TRUE AND read_at IS NOT NULL)
        ),

    CONSTRAINT chk_notification_delivery_status
        CHECK (
            (delivery_status <> 'delivered' OR delivered_at IS NOT NULL)
        ),

    CONSTRAINT chk_notification_deleted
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

-- Ensure notification and recipient belong to the same school.

CREATE OR REPLACE FUNCTION validate_notification_recipient()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_notification_tenant_id UUID;
BEGIN
    SELECT tenant_id
    INTO v_notification_tenant_id
    FROM notifications
    WHERE notification_id = NEW.notification_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Notification does not exist or has been deleted';
    END IF;

    IF v_notification_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Notification recipient must belong to the same school as the notification';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM school_memberships
        WHERE tenant_id = NEW.tenant_id
          AND user_id = NEW.user_id
    ) THEN
        RAISE EXCEPTION
            'Notification recipient must be a member of the same school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_notification_recipient
BEFORE INSERT OR UPDATE OF tenant_id, notification_id, user_id
ON notification_recipients
FOR EACH ROW
EXECUTE FUNCTION validate_notification_recipient();

CREATE INDEX idx_notification_recipients_tenant
    ON notification_recipients(tenant_id);

CREATE INDEX idx_notification_recipients_user
    ON notification_recipients(user_id);

CREATE INDEX idx_notification_recipients_unread
    ON notification_recipients(tenant_id, user_id, is_read)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_notification_recipients_notification
    ON notification_recipients(notification_id);
