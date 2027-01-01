
CREATE TABLE audit_logs (
    audit_log_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    user_id UUID
        REFERENCES user_accounts(user_id),

    user_role VARCHAR(50),

    action VARCHAR(50) NOT NULL
        CHECK (
            action IN (
                'create',
                'update',
                'delete',
                'restore',
                'permanent_delete',
                'login',
                'logout',
                'password_change',
                'password_reset',
                'permission_change',
                'session_terminated',
                'other'
            )
        ),

    entity VARCHAR(100) NOT NULL,

    entity_id UUID,

    old_value JSONB,

    new_value JSONB,

    ip_address INET,

    user_agent TEXT,

    action_description TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Validate that the user belongs to the school.
-- A NULL user_id is permitted for system-generated actions.

CREATE OR REPLACE FUNCTION validate_audit_log_user()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.user_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE tenant_id = NEW.tenant_id
             AND user_id = NEW.user_id
       ) THEN
        RAISE EXCEPTION
            'Audit log user must belong to the same school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_audit_log_user
BEFORE INSERT OR UPDATE OF tenant_id, user_id
ON audit_logs
FOR EACH ROW
EXECUTE FUNCTION validate_audit_log_user();

-- Audit logs are append-only.
-- Prevent normal updates and deletions.

CREATE OR REPLACE FUNCTION prevent_audit_log_modification()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION
        'Audit logs cannot be updated or deleted';
END;
$$;

CREATE TRIGGER trg_prevent_audit_log_update
BEFORE UPDATE ON audit_logs
FOR EACH ROW
EXECUTE FUNCTION prevent_audit_log_modification();

CREATE TRIGGER trg_prevent_audit_log_delete
BEFORE DELETE ON audit_logs
FOR EACH ROW
EXECUTE FUNCTION prevent_audit_log_modification();

-- Indexes

CREATE INDEX idx_audit_logs_tenant
    ON audit_logs(tenant_id);

CREATE INDEX idx_audit_logs_user
    ON audit_logs(user_id);

CREATE INDEX idx_audit_logs_action
    ON audit_logs(tenant_id, action);

CREATE INDEX idx_audit_logs_entity
    ON audit_logs(tenant_id, entity, entity_id);

CREATE INDEX idx_audit_logs_created_at
    ON audit_logs(tenant_id, created_at DESC);
