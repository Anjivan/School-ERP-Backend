
CREATE TABLE public.student_documents (
    document_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    tenant_id UUID NOT NULL
        REFERENCES public.schools(tenant_id)
        ON DELETE RESTRICT,

    student_id UUID NOT NULL
        REFERENCES public.students(student_id)
        ON DELETE RESTRICT,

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
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    uploaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    document_status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (
            document_status IN ('active', 'archived', 'rejected')
        ),

    remarks TEXT,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    deleted_at TIMESTAMPTZ,

    deleted_by UUID
        REFERENCES public.user_accounts(user_id)
        ON DELETE RESTRICT,

    CONSTRAINT chk_student_document_name
        CHECK (length(trim(document_name)) > 0),

    CONSTRAINT chk_student_document_storage_path
        CHECK (
            length(trim(storage_path)) > 0
            AND storage_path NOT LIKE '/%'
            AND storage_path NOT LIKE '%..%'
        ),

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

CREATE OR REPLACE FUNCTION public.validate_student_document()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_student_tenant_id UUID;
    v_membership_status VARCHAR(20);
    v_membership_deleted BOOLEAN;
    v_school_deleted BOOLEAN;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Student document records cannot be permanently deleted';
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NEW.tenant_id IS DISTINCT FROM OLD.tenant_id
           OR NEW.student_id IS DISTINCT FROM OLD.student_id
           OR NEW.storage_path IS DISTINCT FROM OLD.storage_path
           OR NEW.uploaded_by IS DISTINCT FROM OLD.uploaded_by
           OR NEW.uploaded_at IS DISTINCT FROM OLD.uploaded_at
           OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
            RAISE EXCEPTION
                'Student document ownership and upload identity are immutable';
        END IF;

        IF OLD.is_deleted = TRUE AND NEW.is_deleted = FALSE THEN
            RAISE EXCEPTION
                'Restore deleted documents through an authorized restore workflow';
        END IF;
    END IF;

    SELECT tenant_id
    INTO v_student_tenant_id
    FROM public.students
    WHERE student_id = NEW.student_id;

    IF NOT FOUND OR v_student_tenant_id <> NEW.tenant_id THEN
        RAISE EXCEPTION
            'Student document and student must belong to the same school';
    END IF;

    SELECT is_deleted
    INTO v_school_deleted
    FROM public.schools
    WHERE tenant_id = NEW.tenant_id;

    IF NOT FOUND OR v_school_deleted IS TRUE THEN
        RAISE EXCEPTION
            'Cannot modify documents of a deleted school';
    END IF;

    IF NEW.uploaded_by IS NOT NULL THEN
        SELECT membership_status, is_deleted
        INTO v_membership_status, v_membership_deleted
        FROM public.school_memberships
        WHERE tenant_id = NEW.tenant_id
          AND user_id = NEW.uploaded_by;

        IF NOT FOUND
           OR v_membership_status <> 'active'
           OR v_membership_deleted IS TRUE THEN
            RAISE EXCEPTION
                'Uploader must have active membership in the school';
        END IF;
    END IF;

    IF NEW.is_deleted = TRUE THEN
        IF NEW.deleted_by IS NULL OR NEW.deleted_at IS NULL THEN
            RAISE EXCEPTION
                'Deleted documents must record deletion time and user';
        END IF;

        SELECT membership_status, is_deleted
        INTO v_membership_status, v_membership_deleted
        FROM public.school_memberships
        WHERE tenant_id = NEW.tenant_id
          AND user_id = NEW.deleted_by;

        IF NOT FOUND
           OR v_membership_status <> 'active'
           OR v_membership_deleted IS TRUE THEN
            RAISE EXCEPTION
                'Deleting user must have active membership in the school';
        END IF;
    END IF;

    NEW.updated_at := NOW();

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validate_student_document
BEFORE INSERT OR UPDATE OR DELETE
ON public.student_documents
FOR EACH ROW
EXECUTE FUNCTION public.validate_student_document();

CREATE INDEX idx_student_documents_tenant
    ON public.student_documents(tenant_id);

CREATE INDEX idx_student_documents_student
    ON public.student_documents(student_id);

CREATE INDEX idx_student_documents_type
    ON public.student_documents(tenant_id, document_type);

CREATE INDEX idx_student_documents_status
    ON public.student_documents(tenant_id, document_status)
    WHERE is_deleted = FALSE;

CREATE INDEX idx_student_documents_uploaded_at
    ON public.student_documents(student_id, uploaded_at DESC);

CREATE INDEX idx_student_documents_deleted
    ON public.student_documents(tenant_id, is_deleted);

ALTER TABLE public.student_documents
ENABLE ROW LEVEL SECURITY;
