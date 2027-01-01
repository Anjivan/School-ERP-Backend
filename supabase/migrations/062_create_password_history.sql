
CREATE TABLE password_history (
    password_history_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES user_accounts(user_id),

    password_hash TEXT NOT NULL,

    changed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    change_reason VARCHAR(30) NOT NULL DEFAULT 'user_change'
        CHECK (
            change_reason IN (
                'user_change',
                'admin_reset',
                'security_reset',
                'other'
            )
        ),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_password_history_user
    ON password_history(user_id, changed_at DESC);

-- Password history is append-only.
-- Application logic should compare new passwords against recent hashes.

CREATE OR REPLACE FUNCTION prevent_password_history_modification()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION
        'Password history records cannot be updated or deleted';
END;
$$;

CREATE TRIGGER trg_prevent_password_history_update
BEFORE UPDATE ON password_history
FOR EACH ROW
EXECUTE FUNCTION prevent_password_history_modification();

CREATE TRIGGER trg_prevent_password_history_delete
BEFORE DELETE ON password_history
FOR EACH ROW
EXECUTE FUNCTION prevent_password_history_modification();
