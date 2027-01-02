-- Migration 091: which modules each school may use

CREATE TABLE public.school_modules (
    tenant_id UUID PRIMARY KEY REFERENCES public.schools(tenant_id) ON DELETE CASCADE,
    has_attendance BOOLEAN NOT NULL DEFAULT TRUE,
    has_fees BOOLEAN NOT NULL DEFAULT TRUE,
    has_transport BOOLEAN NOT NULL DEFAULT FALSE,
    has_hostel BOOLEAN NOT NULL DEFAULT FALSE,
    has_marketing_module BOOLEAN NOT NULL DEFAULT FALSE,
    show_powered_by BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- No user policies: only the server can read or change this table
ALTER TABLE public.school_modules ENABLE ROW LEVEL SECURITY;
GRANT ALL ON public.school_modules TO service_role;