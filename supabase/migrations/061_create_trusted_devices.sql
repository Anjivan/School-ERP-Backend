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

    CONSTRAINT uq_trusted_device
        UNIQUE (user_id, device_identifier_hash),

    CONSTRAINT chk_trusted_device_verification
        CHECK (
            is_trusted = FALSE
            OR verified_at IS NOT NULL
        ),

    CONSTRAINT chk_trusted_device_revocation
        CHECK (
            device_status <> 'revoked'
            OR revoked_at IS NOT NULL
        )
);

CREATE INDEX idx_trusted_devices_user
    ON trusted_devices(user_id);

CREATE INDEX idx_trusted_devices_tenant
    ON trusted_devices(tenant_id);

CREATE INDEX idx_trusted_devices_status
    ON trusted_devices(user_id, device_status);