
CREATE TABLE notifications (
    notification_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    notification_title VARCHAR(200) NOT NULL,

    notification_message TEXT NOT NULL,

    notification_type VARCHAR(50) NOT NULL
        CHECK (
            notification_type IN (
                'notice',
                'homework',
                'examination_result',
                'fee_reminder',
                'timetable_change',
                'attendance',
                'general',
                'system'
            )
        ),

    target_role VARCHAR(30)
        CHECK (
            target_role IS NULL
            OR target_role IN (
                'admin',
                'teacher',
                'parent',
                'student',
                'all'
            )
        ),

    reference_type VARCHAR(50),

    reference_id UUID,

    notification_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            notification_status IN ('active', 'cancelled')
        ),

    created_by UUID
        REFERENCES user_accounts(user_id),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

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

CREATE INDEX idx_notifications_tenant
    ON notifications(tenant_id);

CREATE INDEX idx_notifications_type
    ON notifications(tenant_id, notification_type);

CREATE INDEX idx_notifications_created_at
    ON notifications(tenant_id, created_at DESC);

CREATE INDEX idx_notifications_status
    ON notifications(tenant_id, notification_status)
    WHERE is_deleted = FALSE;

-- Validate that the creator belongs to the same school.

CREATE OR REPLACE FUNCTION validate_notification_creator()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.created_by IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships sm
           WHERE sm.user_id = NEW.created_by
             AND sm.tenant_id = NEW.tenant_id
       ) THEN
        RAISE EXCEPTION
            'Notification creator must belong to the same school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_notification_creator
BEFORE INSERT OR UPDATE OF tenant_id, created_by
ON notifications
FOR EACH ROW
EXECUTE FUNCTION validate_notification_creator();
