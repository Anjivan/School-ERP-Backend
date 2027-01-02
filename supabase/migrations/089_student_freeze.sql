-- Migration 089: let the admin freeze a student

ALTER TABLE public.students
    ADD COLUMN is_frozen BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN frozen_reason TEXT,
    ADD COLUMN frozen_at TIMESTAMPTZ,
    ADD COLUMN frozen_by UUID REFERENCES public.user_accounts(user_id);