
-- ============================================
-- Migration 056: Audit Logs
-- Vision Reality Multi-Tenant ERP
-- ============================================

CREATE TABLE public.audit_logs (
    audit_log_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    -- NULL tenant_id represents a platform-level action.
    tenant_id UUID
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    user_id UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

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
                'school_created',
                'school_updated',
                'school_suspended',
                'school_activated',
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

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_audit_log_entity
        CHECK (BTRIM(entity) <> ''),

    CONSTRAINT chk_audit_log_user_role
        CHECK (
            user_role IS NULL
            OR BTRIM(user_role) <> ''
        ),

    CONSTRAINT chk_audit_log_description
        CHECK (
            action_description IS NULL
            OR BTRIM(action_description) <> ''
        )
);

-- ============================================
-- Validate Audit Actor
-- ============================================

CREATE OR REPLACE FUNCTION public.validate_audit_log_user()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    -- School-level action:
    -- The actor must have an existing membership
    -- in the specified school.
    IF NEW.tenant_id IS NOT NULL
       AND NEW.user_id IS NOT NULL THEN

        PERFORM 1
        FROM public.school_memberships sm
        WHERE sm.tenant_id = NEW.tenant_id
          AND sm.user_id = NEW.user_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Audit log user must have a membership record in the specified school';
        END IF;

    END IF;

    -- Platform-level actions may have a user actor
    -- or a NULL user_id for system-generated events.
    -- Platform Super Admin authorization is enforced
    -- by the application and RLS security policies.

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_audit_log_user
BEFORE INSERT ON public.audit_logs
FOR EACH ROW
EXECUTE FUNCTION public.validate_audit_log_user();

-- ============================================
-- Append-Only Protection
-- ============================================

CREATE OR REPLACE FUNCTION public.prevent_audit_log_modification()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION
        'Audit logs are append-only and cannot be updated or deleted';
END;
$$;

CREATE TRIGGER trg_prevent_audit_log_update
BEFORE UPDATE ON public.audit_logs
FOR EACH ROW
EXECUTE FUNCTION public.prevent_audit_log_modification();

CREATE TRIGGER trg_prevent_audit_log_delete
BEFORE DELETE ON public.audit_logs
FOR EACH ROW
EXECUTE FUNCTION public.prevent_audit_log_modification();

-- ============================================
-- Indexes
-- ============================================

CREATE INDEX idx_audit_logs_tenant
    ON public.audit_logs (tenant_id);

CREATE INDEX idx_audit_logs_user
    ON public.audit_logs (user_id);

CREATE INDEX idx_audit_logs_action
    ON public.audit_logs (tenant_id, action);

CREATE INDEX idx_audit_logs_entity
    ON public.audit_logs (tenant_id, entity, entity_id);

CREATE INDEX idx_audit_logs_created_at
    ON public.audit_logs (tenant_id, created_at DESC);

CREATE INDEX idx_audit_logs_platform
    ON public.audit_logs (created_at DESC)
    WHERE tenant_id IS NULL;

-- ============================================
-- Row Level Security
-- ============================================

ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- RLS policies will be added during the security migration phase.
-- Direct UPDATE and DELETE privileges must also be restricted.
-- Append-only triggers provide an additional database safeguard.

-- ============================================
-- End of Migration 056
-- ============================================
