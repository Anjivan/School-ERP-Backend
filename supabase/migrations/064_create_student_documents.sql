
CREATE TABLE student_documents (
    document_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES schools(tenant_id),

    student_id UUID NOT NULL
        REFERENCES students(student_id),

    document_type VARCHAR(50) NOT NULL
        CHECK (
            document_type IN (
                'birth_certificate',
                'transfer_certificate',
                'identity_proof',
                'address_proof',
                'previous_marksheet',
                'admission_form',
                'other'
            )
        ),

    document_name VARCHAR(200) NOT NULL,

    storage_path TEXT NOT NULL,

    original_file_name VARCHAR(255),

    mime_type VARCHAR(100),

    file_size_bytes BIGINT,

    uploaded_by UUID
        REFERENCES user_accounts(user_id),

    uploaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    document_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            document_status IN (
                'active',
                'archived',
                'rejected'
            )
        ),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,

    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES user_accounts(user_id),

    CONSTRAINT chk_student_document_file_size
        CHECK (
            file_size_bytes IS NULL
            OR file_size_bytes > 0
        ),

    CONSTRAINT chk_student_document_deleted
        CHECK (
            (
                is_deleted = FALSE
                AND deleted_at IS NULL
                AND deleted_by IS NULL
            )
            OR
            (
                is_deleted = TRUE
                AND deleted_at IS NOT NULL
                AND deleted_by IS NOT NULL
            )
        )
);

-- Validate student and user ownership.

CREATE OR REPLACE FUNCTION validate_student_document()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_student_tenant_id UUID;
BEGIN
    SELECT tenant_id
    INTO v_student_tenant_id
    FROM students
    WHERE student_id = NEW.student_id
      AND is_deleted = FALSE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Student does not exist or has been deleted';
    END IF;

    IF v_student_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Student document and student must belong to the same school';
    END IF;

    IF NEW.uploaded_by IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE tenant_id = NEW.tenant_id
             AND user_id = NEW.uploaded_by
       ) THEN
        RAISE EXCEPTION
            'Uploader must belong to the same school';
    END IF;

    IF NEW.deleted_by IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM school_memberships
           WHERE tenant_id = NEW.tenant_id
             AND user_id = NEW.deleted_by
       ) THEN
        RAISE EXCEPTION
            'Deleting user must belong to the same school';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_student_document
BEFORE INSERT OR UPDATE OF
    tenant_id,
    student_id,
    uploaded_by,
    deleted_by
ON student_documents
FOR EACH ROW
EXECUTE FUNCTION validate_student_document();

CREATE INDEX idx_student_documents_tenant
    ON student_documents(tenant_id);

CREATE INDEX idx_student_documents_student
    ON student_documents(student_id);

CREATE INDEX idx_student_documents_type
    ON student_documents(tenant_id, document_type);

CREATE INDEX idx_student_documents_status
    ON student_documents(tenant_id, document_status)
    WHERE is_deleted = FALSE;
