
CREATE TABLE public.trusted_devices (
    trusted_device_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    tenant_id UUID
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    device_identifier_hash TEXT NOT NULL,
    device_name VARCHAR(150),
    browser_name VARCHAR(100),
    operating_system VARCHAR(100),
    last_ip_address INET,

    is_trusted BOOLEAN NOT NULL DEFAULT FALSE,
    verified_at TIMESTAMPTZ,
    last_used_at TIMESTAMPTZ,

    device_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            device_status IN ('active', 'revoked', 'blocked')
        ),

    revoked_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_trusted_device_hash
        CHECK (length(trim(device_identifier_hash)) >= 32),

    CONSTRAINT chk_trusted_device_verification
        CHECK (
            is_trusted = FALSE
            OR verified_at IS NOT NULL
        ),

    CONSTRAINT chk_trusted_device_revocation
        CHECK (
            (device_status = 'revoked' AND revoked_at IS NOT NULL)
            OR
            (device_status <> 'revoked' AND revoked_at IS NULL)
        )
);

-- Keep device identity unique, including revoked and blocked devices.
CREATE UNIQUE INDEX uq_trusted_device_global
    ON public.trusted_devices(user_id, device_identifier_hash)
    WHERE tenant_id IS NULL;

CREATE UNIQUE INDEX uq_trusted_device_tenant
    ON public.trusted_devices(user_id, tenant_id, device_identifier_hash)
    WHERE tenant_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.validate_trusted_device()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_user_active BOOLEAN;
    v_user_deleted BOOLEAN;
    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
    v_school_status VARCHAR(20);
    v_school_deleted BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Trusted device records cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.user_id IS DISTINCT FROM OLD.user_id
           OR NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.device_identifier_hash IS DISTINCT FROM OLD.device_identifier_hash
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Trusted device identity and ownership are immutable';
        END IF;

        IF OLD.device_status IN ('revoked', 'blocked')
           AND NEW.device_status = 'active' THEN
            RAISE EXCEPTION
                'Revoked or blocked devices cannot be reactivated';
        END IF;

        IF OLD.is_trusted = TRUE
           AND NEW.is_trusted = FALSE
           AND NEW.device_status = 'active' THEN
            RAISE EXCEPTION
                'Removing device trust requires revoking or blocking the device';
        END IF;
    END IF;

    SELECT is_active, is_deleted
    INTO v_user_active, v_user_deleted
    FROM public.user_accounts
    WHERE user_id = NEW.user_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Trusted device user does not exist';
    END IF;

    IF NEW.device_status = 'active'
       AND (
           v_user_active IS NOT TRUE
           OR v_user_deleted IS TRUE
       ) THEN
        RAISE EXCEPTION
            'Active trusted devices require an active user account';
    END IF;

    IF NEW.tenant_id IS NOT NULL THEN
        SELECT membership_status, is_deleted
        INTO v_membership_status, v_membership_deleted
        FROM public.school_memberships
        WHERE user_id = NEW.user_id
          AND tenant_id = NEW.tenant_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Trusted device user must belong to the selected school';
        END IF;

        SELECT status, is_deleted
        INTO v_school_status, v_school_deleted
        FROM public.schools
        WHERE tenant_id = NEW.tenant_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Trusted device school does not exist';
        END IF;

        IF NEW.device_status = 'active'
           AND (
               v_membership_status <> 'active'
               OR v_membership_deleted IS TRUE
               OR v_school_status <> 'active'
               OR v_school_deleted IS TRUE
           ) THEN
            RAISE EXCEPTION
                'Active trusted devices require an active user membership and school';
        END IF;
    END IF;

    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_trusted_device
BEFORE INSERT OR UPDATE OR DELETE
ON public.trusted_devices
FOR EACH ROW
EXECUTE FUNCTION public.validate_trusted_device();

CREATE INDEX idx_trusted_devices_user
    ON public.trusted_devices(user_id);

CREATE INDEX idx_trusted_devices_tenant
    ON public.trusted_devices(tenant_id)
    WHERE tenant_id IS NOT NULL;

CREATE INDEX idx_trusted_devices_status
    ON public.trusted_devices(user_id, device_status);

CREATE INDEX idx_trusted_devices_last_used
    ON public.trusted_devices(last_used_at DESC);

ALTER TABLE public.trusted_devices
ENABLE ROW LEVEL SECURITY;
