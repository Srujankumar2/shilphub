-- ============================================================================
-- ShilpHub Phase 4 — Migration 006: Security Hardening (Fixes S-01 to S-05)
-- ============================================================================
-- Resolves every finding from the Phase 4 database security review:
--   S-01: Blocks direct client INSERT/UPDATE bypassing transaction RPCs
--   S-02: Eliminates client-side price manipulation on orders & rentals
--   S-03: Enforces active (non-suspended) account status on all write paths
--   S-04: Protects private contact info (email/phone) & exact street addresses
--   S-05: Locks down SECURITY DEFINER EXECUTE privileges explicitly
-- ============================================================================

-- ----------------------------------------------------------------------------
-- S-03: Active (non-suspended, non-archived) account helper
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_active_account()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.account_status = 'active'
      AND p.archived_at IS NULL
  );
$$;

-- Tighten marketplace write policies to require an active account
DROP POLICY IF EXISTS worker_profiles_insert_worker ON public.worker_profiles;
CREATE POLICY worker_profiles_insert_worker ON public.worker_profiles
  FOR INSERT WITH CHECK (
    profile_id = auth.uid()
    AND public.is_active_account()
    AND public.has_role(auth.uid(), 'worker')
  );

DROP POLICY IF EXISTS worker_profiles_update_owner_or_admin ON public.worker_profiles;
CREATE POLICY worker_profiles_update_owner_or_admin ON public.worker_profiles
  FOR UPDATE USING (
    (profile_id = auth.uid() AND public.is_active_account())
    OR public.is_super_admin()
  )
  WITH CHECK (
    (profile_id = auth.uid() AND public.is_active_account())
    OR public.is_super_admin()
  );

DROP POLICY IF EXISTS jobs_insert_contractor ON public.jobs;
CREATE POLICY jobs_insert_contractor ON public.jobs
  FOR INSERT WITH CHECK (
    contractor_id = auth.uid()
    AND public.is_active_account()
    AND public.has_role(auth.uid(), 'contractor')
  );

DROP POLICY IF EXISTS jobs_update_owner_or_admin ON public.jobs;
CREATE POLICY jobs_update_owner_or_admin ON public.jobs
  FOR UPDATE USING (
    (contractor_id = auth.uid() AND public.is_active_account())
    OR public.is_super_admin()
  )
  WITH CHECK (
    (contractor_id = auth.uid() AND public.is_active_account())
    OR public.is_super_admin()
  );

DROP POLICY IF EXISTS job_apps_insert_worker ON public.job_applications;
CREATE POLICY job_apps_insert_worker ON public.job_applications
  FOR INSERT WITH CHECK (
    public.is_active_account()
    AND public.has_role(auth.uid(), 'worker')
    AND EXISTS (
      SELECT 1 FROM public.worker_profiles wp
      WHERE wp.id = worker_id AND wp.profile_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS materials_insert_supplier ON public.materials;
CREATE POLICY materials_insert_supplier ON public.materials
  FOR INSERT WITH CHECK (
    supplier_id = auth.uid()
    AND public.is_active_account()
    AND public.has_role(auth.uid(), 'supplier')
  );

DROP POLICY IF EXISTS materials_update_owner_or_admin ON public.materials;
CREATE POLICY materials_update_owner_or_admin ON public.materials
  FOR UPDATE USING (
    (supplier_id = auth.uid() AND public.is_active_account())
    OR public.is_super_admin()
  )
  WITH CHECK (
    (supplier_id = auth.uid() AND public.is_active_account())
    OR public.is_super_admin()
  );

DROP POLICY IF EXISTS equipment_insert_owner ON public.equipment;
CREATE POLICY equipment_insert_owner ON public.equipment
  FOR INSERT WITH CHECK (
    owner_id = auth.uid()
    AND public.is_active_account()
    AND public.has_role(auth.uid(), 'equipment_owner')
  );

DROP POLICY IF EXISTS equipment_update_owner_or_admin ON public.equipment;
CREATE POLICY equipment_update_owner_or_admin ON public.equipment
  FOR UPDATE USING (
    (owner_id = auth.uid() AND public.is_active_account())
    OR public.is_super_admin()
  )
  WITH CHECK (
    (owner_id = auth.uid() AND public.is_active_account())
    OR public.is_super_admin()
  );

DROP POLICY IF EXISTS messages_insert_member ON public.messages;
CREATE POLICY messages_insert_member ON public.messages
  FOR INSERT WITH CHECK (
    sender_id = auth.uid()
    AND public.is_active_account()
    AND public.is_conversation_member(conversation_id)
  );

DROP POLICY IF EXISTS conversations_insert_auth ON public.conversations;
CREATE POLICY conversations_insert_auth ON public.conversations
  FOR INSERT WITH CHECK (
    created_by = auth.uid()
    AND public.is_active_account()
  );

DROP POLICY IF EXISTS saved_addresses_manage_own ON public.saved_addresses;
CREATE POLICY saved_addresses_manage_own ON public.saved_addresses
  FOR ALL USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid() AND public.is_active_account());

DROP POLICY IF EXISTS reports_insert_auth ON public.reports;
CREATE POLICY reports_insert_auth ON public.reports
  FOR INSERT WITH CHECK (
    reporter_id = auth.uid()
    AND public.is_active_account()
  );

-- ----------------------------------------------------------------------------
-- S-01 / S-02: Remove ALL direct client writes on orders, order_items, rentals
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS orders_insert_buyer ON public.orders;
DROP POLICY IF EXISTS orders_update_participants ON public.orders;
DROP POLICY IF EXISTS order_items_insert_buyer ON public.order_items;
DROP POLICY IF EXISTS rentals_insert_renter ON public.rentals;
DROP POLICY IF EXISTS rentals_update_participants ON public.rentals;

-- Hardened place_material_order: enforces active account + server-side price
CREATE OR REPLACE FUNCTION public.place_material_order(
  p_material_id uuid,
  p_quantity numeric,
  p_fulfillment_method text,
  p_destination_address text,
  p_destination_lat double precision DEFAULT NULL,
  p_destination_lng double precision DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_buyer_id uuid := auth.uid();
  v_material public.materials%ROWTYPE;
  v_order_id uuid;
  v_total numeric(14, 2);
BEGIN
  IF v_buyer_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required to place an order.';
  END IF;

  IF NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Suspended or inactive accounts cannot place orders.';
  END IF;

  IF p_fulfillment_method NOT IN ('pickup', 'delivery') THEN
    RAISE EXCEPTION 'Invalid fulfillment method: %', p_fulfillment_method;
  END IF;

  IF p_quantity IS NULL OR p_quantity <= 0 THEN
    RAISE EXCEPTION 'Order quantity must be greater than zero.';
  END IF;

  SELECT * INTO v_material
  FROM public.materials
  WHERE id = p_material_id
    AND archived_at IS NULL
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material not found or archived.';
  END IF;

  IF v_material.supplier_id = v_buyer_id THEN
    RAISE EXCEPTION 'Suppliers cannot order their own material listing.';
  END IF;

  IF v_material.quantity < p_quantity THEN
    RAISE EXCEPTION 'Insufficient stock: requested %, available %.', p_quantity, v_material.quantity;
  END IF;

  -- Price ALWAYS computed from authoritative database row
  v_total := round(v_material.price * p_quantity, 2);

  UPDATE public.materials
  SET quantity = quantity - p_quantity
  WHERE id = p_material_id;

  INSERT INTO public.orders (
    buyer_id,
    supplier_id,
    total_amount,
    status,
    fulfillment_method,
    delivery_location,
    origin_address,
    origin_latitude,
    origin_longitude,
    destination_address,
    destination_latitude,
    destination_longitude
  ) VALUES (
    v_buyer_id,
    v_material.supplier_id,
    v_total,
    'pending',
    p_fulfillment_method,
    p_destination_address,
    COALESCE(v_material.warehouse_address, v_material.location),
    v_material.latitude,
    v_material.longitude,
    p_destination_address,
    p_destination_lat,
    p_destination_lng
  )
  RETURNING id INTO v_order_id;

  INSERT INTO public.order_items (
    order_id,
    material_id,
    quantity,
    unit,
    unit_price
  ) VALUES (
    v_order_id,
    v_material.id,
    p_quantity,
    v_material.unit,
    v_material.price
  );

  RETURN v_order_id;
END;
$$;

-- Controlled order status transitions
CREATE OR REPLACE FUNCTION public.update_order_status(
  p_order_id uuid,
  p_new_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_order public.orders%ROWTYPE;
BEGIN
  IF v_actor IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required.';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.';
  END IF;

  IF p_new_status = 'cancelled' THEN
    IF v_actor <> v_order.buyer_id AND v_actor <> v_order.supplier_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Not authorized to cancel this order.';
    END IF;
    IF v_order.status IN ('delivered', 'cancelled') THEN
      RAISE EXCEPTION 'Cannot cancel an order in status %.', v_order.status;
    END IF;
  ELSIF p_new_status IN ('confirmed', 'dispatched', 'delivered') THEN
    IF v_actor <> v_order.supplier_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Only the supplier or super_admin can advance order status.';
    END IF;
  ELSE
    RAISE EXCEPTION 'Invalid order status: %', p_new_status;
  END IF;

  UPDATE public.orders SET status = p_new_status WHERE id = p_order_id;

  IF public.is_super_admin() AND v_actor <> v_order.supplier_id AND v_actor <> v_order.buyer_id THEN
    INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
    VALUES (v_actor, 'order_status_override', 'order', p_order_id::text, 'Status set to ' || p_new_status);
  END IF;
END;
$$;

-- Atomic equipment rental request with server-side price calculation
CREATE OR REPLACE FUNCTION public.request_equipment_rental(
  p_equipment_id uuid,
  p_start_date timestamptz,
  p_end_date timestamptz,
  p_duration_units integer,
  p_fulfillment_method text,
  p_destination_address text,
  p_destination_lat double precision DEFAULT NULL,
  p_destination_lng double precision DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_renter_id uuid := auth.uid();
  v_equipment public.equipment%ROWTYPE;
  v_rental_id uuid;
  v_estimated numeric(14, 2);
BEGIN
  IF v_renter_id IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required to request a rental.';
  END IF;

  IF p_end_date <= p_start_date THEN
    RAISE EXCEPTION 'Rental end date must be after start date.';
  END IF;

  IF p_duration_units IS NULL OR p_duration_units <= 0 THEN
    RAISE EXCEPTION 'Duration units must be greater than zero.';
  END IF;

  IF p_fulfillment_method NOT IN ('pickup', 'delivery') THEN
    RAISE EXCEPTION 'Invalid fulfillment method: %', p_fulfillment_method;
  END IF;

  SELECT * INTO v_equipment
  FROM public.equipment
  WHERE id = p_equipment_id AND archived_at IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Equipment not found or archived.';
  END IF;

  IF v_equipment.owner_id = v_renter_id THEN
    RAISE EXCEPTION 'Owners cannot rent their own equipment.';
  END IF;

  -- Estimate ALWAYS computed from authoritative DB rental_price
  v_estimated := round(v_equipment.rental_price * p_duration_units, 2);

  INSERT INTO public.rentals (
    equipment_id,
    renter_id,
    owner_id,
    start_date,
    end_date,
    price_unit,
    duration_units,
    estimated_amount,
    status,
    fulfillment_method,
    location,
    origin_address,
    origin_latitude,
    origin_longitude,
    destination_address,
    destination_latitude,
    destination_longitude
  ) VALUES (
    v_equipment.id,
    v_renter_id,
    v_equipment.owner_id,
    p_start_date,
    p_end_date,
    v_equipment.price_unit,
    p_duration_units,
    v_estimated,
    'requested',
    p_fulfillment_method,
    p_destination_address,
    COALESCE(v_equipment.yard_address, v_equipment.location),
    v_equipment.latitude,
    v_equipment.longitude,
    p_destination_address,
    p_destination_lat,
    p_destination_lng
  )
  RETURNING id INTO v_rental_id;

  RETURN v_rental_id;
END;
$$;

-- Controlled rental status transitions (translates GiST overlap error cleanly)
CREATE OR REPLACE FUNCTION public.update_rental_status(
  p_rental_id uuid,
  p_new_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_rental public.rentals%ROWTYPE;
BEGIN
  IF v_actor IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required.';
  END IF;

  SELECT * INTO v_rental FROM public.rentals WHERE id = p_rental_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Rental not found.';
  END IF;

  IF p_new_status = 'cancelled' THEN
    IF v_actor <> v_rental.renter_id AND v_actor <> v_rental.owner_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Not authorized to cancel this rental.';
    END IF;
  ELSIF p_new_status IN ('approved', 'active', 'completed') THEN
    IF v_actor <> v_rental.owner_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Only the equipment owner or super_admin can advance rental status.';
    END IF;
  ELSE
    RAISE EXCEPTION 'Invalid rental status: %', p_new_status;
  END IF;

  BEGIN
    UPDATE public.rentals SET status = p_new_status WHERE id = p_rental_id;
  EXCEPTION
    WHEN exclusion_violation THEN
      RAISE EXCEPTION 'Booking conflict: this equipment is already approved or active during the selected dates.';
  END;

  IF public.is_super_admin() AND v_actor <> v_rental.owner_id AND v_actor <> v_rental.renter_id THEN
    INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
    VALUES (v_actor, 'rental_status_override', 'rental', p_rental_id::text, 'Status set to ' || p_new_status);
  END IF;
END;
$$;

-- ----------------------------------------------------------------------------
-- S-04: Protect private contact fields & exact street addresses
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS profiles_select_marketplace ON public.profiles;

CREATE OR REPLACE FUNCTION public.get_marketplace_profiles(p_ids uuid[] DEFAULT NULL)
RETURNS TABLE (
  id uuid,
  full_name text,
  company_name text,
  location text,
  avatar_url text,
  is_verified boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT p.id, p.full_name, p.company_name, p.location, p.avatar_url, p.is_verified
  FROM public.profiles p
  WHERE p.archived_at IS NULL
    AND p.account_status = 'active'
    AND (p_ids IS NULL OR p.id = ANY(p_ids));
$$;

-- Audited operational lookup for exact material warehouse or equipment yard address
CREATE OR REPLACE FUNCTION public.get_listing_exact_address(
  p_target_type text,
  p_target_id uuid
)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_address text;
  v_owner uuid;
BEGIN
  IF v_actor IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required.';
  END IF;

  IF p_target_type = 'material' THEN
    SELECT supplier_id, COALESCE(warehouse_address, location)
    INTO v_owner, v_address
    FROM public.materials WHERE id = p_target_id;
  ELSIF p_target_type = 'equipment' THEN
    SELECT owner_id, COALESCE(yard_address, location)
    INTO v_owner, v_address
    FROM public.equipment WHERE id = p_target_id;
  ELSE
    RAISE EXCEPTION 'Invalid target_type: %', p_target_type;
  END IF;

  IF v_actor = v_owner THEN
    RETURN v_address;
  END IF;

  IF public.is_super_admin() THEN
    INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
    VALUES (v_actor, 'view_exact_address', p_target_type, p_target_id::text, 'Operational address lookup');
    RETURN v_address;
  END IF;

  RAISE EXCEPTION 'Not authorized to view exact street address for this listing.';
END;
$$;

-- ----------------------------------------------------------------------------
-- S-05: Lock down SECURITY DEFINER EXECUTE privileges explicitly
-- ----------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.handle_new_auth_user() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.has_role(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.is_super_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_super_admin() TO authenticated;
REVOKE ALL ON FUNCTION public.is_active_account() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_active_account() TO authenticated;
REVOKE ALL ON FUNCTION public.is_conversation_member(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_conversation_member(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.place_material_order(uuid, numeric, text, text, double precision, double precision) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.place_material_order(uuid, numeric, text, text, double precision, double precision) TO authenticated;
REVOKE ALL ON FUNCTION public.update_order_status(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_order_status(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.request_equipment_rental(uuid, timestamptz, timestamptz, integer, text, text, double precision, double precision) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_equipment_rental(uuid, timestamptz, timestamptz, integer, text, text, double precision, double precision) TO authenticated;
REVOKE ALL ON FUNCTION public.update_rental_status(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_rental_status(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.log_admin_event(text, text, text, text, jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.log_admin_event(text, text, text, text, jsonb) TO authenticated;
REVOKE ALL ON FUNCTION public.get_listing_exact_address(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_listing_exact_address(text, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.get_marketplace_profiles(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_marketplace_profiles(uuid[]) TO anon, authenticated;
