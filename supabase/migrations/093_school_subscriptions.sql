-- Migration 093: school subscriptions and paid add-ons

ALTER TABLE public.school_modules
    ADD COLUMN has_notifications BOOLEAN NOT NULL DEFAULT FALSE;

-- One new row for every change, so pricing history is kept
CREATE TABLE public.school_subscriptions (
    subscription_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES public.schools(tenant_id),
    billing_type VARCHAR(20) NOT NULL CHECK (billing_type IN ('per_student', 'yearly')),
    rate_per_student NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (rate_per_student >= 0),
    yearly_fee NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (yearly_fee >= 0),
    setup_fee NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (setup_fee >= 0),
    addons JSONB NOT NULL DEFAULT '[]',
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    created_by UUID,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (end_date > start_date)
);

CREATE INDEX idx_school_subscriptions_tenant
    ON public.school_subscriptions (tenant_id, created_at DESC);

-- No user policies: only the server can read or change this table
ALTER TABLE public.school_subscriptions ENABLE ROW LEVEL SECURITY;
GRANT ALL ON public.school_subscriptions TO service_role;