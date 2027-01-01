
CREATE TABLE trusted_devices (
    trusted_device_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES user_accounts(user_id),

    tenant_id UUID
        REFERENCES schools(tenant_id),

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
            device_status IN (
                'active',
                'revoked',
                'blocked'
            )
        ),

    revoked_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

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

-- Separate uniqueness rules for platform-level and school-level devices.

CREATE UNIQUE INDEX uq_trusted_device_global
    ON trusted_devices(user_id, device_identifier_hash)
    WHERE tenant_id IS NULL;

CREATE UNIQUE INDEX uq_trusted_device_tenant
    ON trusted_devices(user_id, tenant_id, device_identifier_hash)
    WHERE tenant_id IS NOT NULL;

-- Validate school membership for school-level devices.

CREATE OR REPLACE FUNCTION validate_trusted_device()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.tenant_id IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE user_id = NEW.user_id
             AND tenant_id = NEW.tenant_id
       ) THEN
        RAISE EXCEPTION
            'Trusted device user must belong to the selected school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_trusted_device
BEFORE INSERT OR UPDATE OF user_id, tenant_id
ON trusted_devices
FOR EACH ROW
EXECUTE FUNCTION validate_trusted_device();

CREATE INDEX idx_trusted_devices_user
    ON trusted_devices(user_id);

CREATE INDEX idx_trusted_devices_tenant
    ON trusted_devices(tenant_id);

CREATE INDEX idx_trusted_devices_status
    ON trusted_devices(user_id, device_status);
