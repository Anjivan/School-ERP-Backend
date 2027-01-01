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