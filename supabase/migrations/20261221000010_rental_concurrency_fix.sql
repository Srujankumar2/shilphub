-- Migration 010: Serialize rental status transitions.
-- Preserve existing permissions, constraints and audit logging.

BEGIN;

CREATE OR REPLACE FUNCTION public.update_rental_status(
    p_rental_id uuid,
    p_new_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_actor uuid := auth.uid();
    v_rental public.rentals%ROWTYPE;
    v_equipment_id uuid;
BEGIN
    IF v_actor IS NULL OR NOT public.is_active_account() THEN
        RAISE EXCEPTION 'Active authenticated account required.';
    END IF;

    -- Identify equipment before acquiring any rental row lock.
    SELECT equipment_id INTO v_equipment_id
    FROM public.rentals
    WHERE id = p_rental_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Rental not found.';
    END IF;

    -- Serialize status changes for the same equipment.
    PERFORM pg_advisory_xact_lock(
        hashtextextended(
            'shilphub_rental:' || v_equipment_id::text,
            0
        )
    );

    -- Re-read and lock the current rental record.
    SELECT * INTO v_rental
    FROM public.rentals
    WHERE id = p_rental_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Rental not found.';
    END IF;

    IF v_rental.equipment_id IS DISTINCT FROM v_equipment_id THEN
        RAISE EXCEPTION 'Rental equipment changed. Retry the request.';
    END IF;

    IF v_rental.status IN ('completed', 'cancelled') THEN
        RAISE EXCEPTION
            'Rental in terminal status % cannot transition.',
            v_rental.status;
    END IF;

    IF p_new_status = 'cancelled' THEN
        IF v_actor <> v_rental.renter_id
           AND v_actor <> v_rental.owner_id
           AND NOT public.is_super_admin() THEN
            RAISE EXCEPTION
                'Not authorized to cancel/reject this rental.';
        END IF;

        IF v_rental.status NOT IN ('requested', 'approved') THEN
            RAISE EXCEPTION
                'Cannot cancel an active rental in status %.',
                v_rental.status;
        END IF;

    ELSIF v_rental.status = 'requested'
          AND p_new_status = 'approved' THEN

        IF v_actor <> v_rental.owner_id
           AND NOT public.is_super_admin() THEN
            RAISE EXCEPTION
                'Only owner or super_admin can approve.';
        END IF;

    ELSIF v_rental.status = 'approved'
          AND p_new_status = 'active' THEN

        IF v_actor <> v_rental.owner_id
           AND NOT public.is_super_admin() THEN
            RAISE EXCEPTION
                'Only owner or super_admin can activate.';
        END IF;

    ELSIF v_rental.status = 'active'
          AND p_new_status = 'completed' THEN

        IF v_actor <> v_rental.owner_id
           AND NOT public.is_super_admin() THEN
            RAISE EXCEPTION
                'Only owner or super_admin can complete.';
        END IF;

    ELSE
        RAISE EXCEPTION
            'Invalid rental transition: % -> %.',
            v_rental.status, p_new_status;
    END IF;

    -- Keep the existing GiST exclusion constraint as protection.
    BEGIN
        UPDATE public.rentals
        SET status = p_new_status
        WHERE id = p_rental_id;

    EXCEPTION
        WHEN exclusion_violation THEN
            RAISE EXCEPTION
                'Booking conflict: equipment already approved or active during those dates.';
    END;

    -- Preserve Super Admin audit logging.
    IF public.is_super_admin()
       AND v_actor <> v_rental.owner_id
       AND v_actor <> v_rental.renter_id THEN

        INSERT INTO public.audit_logs (
            actor_id,
            action,
            target_type,
            target_id,
            summary
        )
        VALUES (
            v_actor,
            'rental_status_override',
            'rental',
            p_rental_id::text,
            v_rental.status || ' -> ' || p_new_status
        );
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION
    public.update_rental_status(uuid, text)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
    public.update_rental_status(uuid, text)
TO authenticated;

COMMIT;
