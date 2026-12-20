-- ============================================================================
-- ShilpHub Phase 4 — Migration 007: Final Security & Transaction Hardening
-- ============================================================================
-- Addresses independent review findings S-12 through S-21 plus completeness
-- invariants. Designed to run after migrations 001–006.
-- NOTE: PostGIS compatibility uses search_path = public, extensions, pg_temp.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Schema setup: non-exposed private schema for internal helpers (S-20)
-- ----------------------------------------------------------------------------
CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;

-- ----------------------------------------------------------------------------
-- S-14 & S-20: Hardened security helpers (suspended admins lose privileges;
-- safe false return when auth.uid() IS NULL so anon SELECTs never crash)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_active_account()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.account_status = 'active'
      AND p.archived_at IS NULL
  );
$$;

CREATE OR REPLACE FUNCTION public.has_role(p_user_id uuid, p_role text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT p_user_id IS NOT NULL AND EXISTS (
    SELECT 1
    FROM public.user_roles ur
    JOIN public.profiles p ON p.id = ur.user_id
    WHERE ur.user_id = p_user_id
      AND ur.role = p_role
      AND p.account_status = 'active'
      AND p.archived_at IS NULL
  );
$$;

CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT public.has_role(auth.uid(), 'super_admin');
$$;

CREATE OR REPLACE FUNCTION public.is_conversation_member(p_conversation_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1
    FROM public.conversation_members cm
    WHERE cm.conversation_id = p_conversation_id
      AND cm.user_id = auth.uid()
  );
$$;

-- Safe for anon RLS evaluation on public marketplace SELECT policies (returns false)
REVOKE ALL ON FUNCTION public.is_active_account() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_active_account() TO anon, authenticated;
REVOKE ALL ON FUNCTION public.has_role(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, text) TO anon, authenticated;
REVOKE ALL ON FUNCTION public.is_super_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_super_admin() TO anon, authenticated;
REVOKE ALL ON FUNCTION public.is_conversation_member(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_conversation_member(uuid) TO authenticated;

-- ----------------------------------------------------------------------------
-- S-13: Approximate public coordinates & private location column protection
-- ----------------------------------------------------------------------------
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS approx_latitude double precision,
  ADD COLUMN IF NOT EXISTS approx_longitude double precision,
  ADD COLUMN IF NOT EXISTS approx_geo_point geography(Point, 4326);

ALTER TABLE public.worker_profiles
  ADD COLUMN IF NOT EXISTS approx_latitude double precision,
  ADD COLUMN IF NOT EXISTS approx_longitude double precision,
  ADD COLUMN IF NOT EXISTS approx_geo_point geography(Point, 4326);

ALTER TABLE public.jobs
  ADD COLUMN IF NOT EXISTS approx_latitude double precision,
  ADD COLUMN IF NOT EXISTS approx_longitude double precision,
  ADD COLUMN IF NOT EXISTS approx_geo_point geography(Point, 4326);

ALTER TABLE public.materials
  ADD COLUMN IF NOT EXISTS approx_latitude double precision,
  ADD COLUMN IF NOT EXISTS approx_longitude double precision,
  ADD COLUMN IF NOT EXISTS approx_geo_point geography(Point, 4326);

ALTER TABLE public.equipment
  ADD COLUMN IF NOT EXISTS approx_latitude double precision,
  ADD COLUMN IF NOT EXISTS approx_longitude double precision,
  ADD COLUMN IF NOT EXISTS approx_geo_point geography(Point, 4326);

-- Derive BOTH exact geo_point and rounded (~1.1 km) approx_* on write
-- Prevents clients from directly spoofing derived geo_point / approx_geo_point
CREATE OR REPLACE FUNCTION public.sync_geo_point()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, extensions, pg_temp
AS $$
BEGIN
  IF NEW.latitude IS NOT NULL AND NEW.longitude IS NOT NULL THEN
    NEW.geo_point := ST_SetSRID(
      ST_MakePoint(NEW.longitude, NEW.latitude),
      4326
    )::geography;
    IF TG_TABLE_NAME IN ('profiles', 'worker_profiles', 'jobs', 'materials', 'equipment') THEN
      NEW.approx_latitude := round(NEW.latitude::numeric, 2)::double precision;
      NEW.approx_longitude := round(NEW.longitude::numeric, 2)::double precision;
      NEW.approx_geo_point := ST_SetSRID(
        ST_MakePoint(NEW.approx_longitude, NEW.approx_latitude),
        4326
      )::geography;
    END IF;
  ELSE
    NEW.geo_point := NULL;
    IF TG_TABLE_NAME IN ('profiles', 'worker_profiles', 'jobs', 'materials', 'equipment') THEN
      NEW.approx_latitude := NULL;
      NEW.approx_longitude := NULL;
      NEW.approx_geo_point := NULL;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

-- Restrict exact coordinates & exact street addresses via column-level grants
REVOKE SELECT ON public.materials FROM anon, authenticated;
GRANT SELECT (
  id, supplier_id, name, category, description, price, unit, quantity,
  location, image_url, approx_latitude, approx_longitude, archived_at,
  created_at, updated_at
) ON public.materials TO anon, authenticated;

REVOKE SELECT ON public.equipment FROM anon, authenticated;
GRANT SELECT (
  id, owner_id, name, category, description, rental_price, price_unit,
  is_available, location, image_url, approx_latitude, approx_longitude,
  archived_at, created_at, updated_at
) ON public.equipment TO anon, authenticated;

REVOKE SELECT ON public.worker_profiles FROM anon, authenticated;
GRANT SELECT (
  id, profile_id, skills, experience_years, expected_wage, wage_unit,
  location, service_radius_km, is_available, bio, rating, completed_jobs,
  approx_latitude, approx_longitude, archived_at, created_at, updated_at
) ON public.worker_profiles TO anon, authenticated;

REVOKE SELECT ON public.jobs FROM anon, authenticated;
GRANT SELECT (
  id, contractor_id, title, description, required_skills, salary, salary_unit,
  location, workers_required, start_date, duration, status,
  approx_latitude, approx_longitude, archived_at, created_at, updated_at
) ON public.jobs TO anon, authenticated;

-- Prevent clients from directly writing derived geospatial columns or
-- bypassing RPCs via Supabase's default table-level grants.
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON
  public.orders,
  public.order_items,
  public.rentals,
  public.conversations,
  public.conversation_members,
  public.user_roles,
  public.audit_logs
  FROM anon, authenticated;

REVOKE INSERT, UPDATE ON
  public.worker_profiles,
  public.jobs,
  public.materials,
  public.equipment,
  public.profiles,
  public.saved_addresses
  FROM anon, authenticated;

REVOKE DELETE ON
  public.worker_profiles,
  public.jobs,
  public.materials,
  public.equipment,
  public.profiles
  FROM anon, authenticated;

-- Explicitly grant ONLY allowed writable columns (derived geo_* & protected fields excluded)
GRANT INSERT (
  profile_id, skills, experience_years, expected_wage, wage_unit, location,
  service_radius_km, is_available, bio, latitude, longitude, archived_at
) ON public.worker_profiles TO authenticated;
GRANT UPDATE (
  skills, experience_years, expected_wage, wage_unit, location,
  service_radius_km, is_available, bio, latitude, longitude, archived_at
) ON public.worker_profiles TO authenticated;

GRANT INSERT (
  contractor_id, title, description, required_skills, salary, salary_unit,
  location, workers_required, start_date, duration, status, latitude, longitude, archived_at
) ON public.jobs TO authenticated;
GRANT UPDATE (
  title, description, required_skills, salary, salary_unit,
  location, workers_required, start_date, duration, status, latitude, longitude, archived_at
) ON public.jobs TO authenticated;

GRANT INSERT (
  supplier_id, name, category, description, price, unit, quantity,
  location, warehouse_address, image_url, latitude, longitude, archived_at
) ON public.materials TO authenticated;
GRANT UPDATE (
  name, category, description, price, unit, quantity,
  location, warehouse_address, image_url, latitude, longitude, archived_at
) ON public.materials TO authenticated;

GRANT INSERT (
  owner_id, name, category, description, rental_price, price_unit, is_available,
  location, yard_address, image_url, latitude, longitude, archived_at
) ON public.equipment TO authenticated;
GRANT UPDATE (
  name, category, description, rental_price, price_unit, is_available,
  location, yard_address, image_url, latitude, longitude, archived_at
) ON public.equipment TO authenticated;

GRANT UPDATE (
  full_name, phone_number, location, company_name, bio, avatar_url,
  latitude, longitude
) ON public.profiles TO authenticated;

GRANT INSERT (
  user_id, label, address_type, formatted_address, city,
  latitude, longitude, is_default
) ON public.saved_addresses TO authenticated;
GRANT UPDATE (
  label, address_type, formatted_address, city,
  latitude, longitude, is_default
) ON public.saved_addresses TO authenticated;

-- Spatial GIST indexes on approximate public discovery points
CREATE INDEX IF NOT EXISTS idx_worker_profiles_approx_geo ON public.worker_profiles USING GIST (approx_geo_point);
CREATE INDEX IF NOT EXISTS idx_jobs_approx_geo ON public.jobs USING GIST (approx_geo_point);
CREATE INDEX IF NOT EXISTS idx_materials_approx_geo ON public.materials USING GIST (approx_geo_point);
CREATE INDEX IF NOT EXISTS idx_equipment_approx_geo ON public.equipment USING GIST (approx_geo_point);

-- Update nearby RPCs to compute distance from approximate public coordinates
CREATE OR REPLACE FUNCTION public.find_nearby_workers(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 50,
  p_skill text DEFAULT NULL
)
RETURNS TABLE (
  id uuid, profile_id uuid, skills text[], experience_years integer,
  expected_wage numeric, wage_unit text, location text,
  is_available boolean, distance_km double precision
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path = public, extensions, pg_temp
AS $$
  WITH origin AS (
    SELECT ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography AS pt
  )
  SELECT wp.id, wp.profile_id, wp.skills, wp.experience_years,
         wp.expected_wage, wp.wage_unit, wp.location, wp.is_available,
         ST_Distance(wp.approx_geo_point, o.pt) / 1000.0 AS distance_km
  FROM public.worker_profiles wp
  CROSS JOIN origin o
  WHERE wp.archived_at IS NULL
    AND wp.approx_geo_point IS NOT NULL
    AND (p_skill IS NULL OR p_skill = ANY(wp.skills))
    AND (p_radius_km IS NULL OR ST_DWithin(wp.approx_geo_point, o.pt, p_radius_km * 1000.0))
  ORDER BY distance_km ASC;
$$;

CREATE OR REPLACE FUNCTION public.find_nearby_jobs(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 50,
  p_skill text DEFAULT NULL
)
RETURNS TABLE (
  id uuid, contractor_id uuid, title text, required_skills text[],
  salary numeric, salary_unit text, location text,
  workers_required integer, status text, distance_km double precision
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path = public, extensions, pg_temp
AS $$
  WITH origin AS (
    SELECT ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography AS pt
  )
  SELECT j.id, j.contractor_id, j.title, j.required_skills,
         j.salary, j.salary_unit, j.location, j.workers_required, j.status,
         ST_Distance(j.approx_geo_point, o.pt) / 1000.0 AS distance_km
  FROM public.jobs j
  CROSS JOIN origin o
  WHERE j.archived_at IS NULL
    AND j.status = 'open'
    AND j.approx_geo_point IS NOT NULL
    AND (p_skill IS NULL OR p_skill = ANY(j.required_skills))
    AND (p_radius_km IS NULL OR ST_DWithin(j.approx_geo_point, o.pt, p_radius_km * 1000.0))
  ORDER BY distance_km ASC;
$$;

CREATE OR REPLACE FUNCTION public.find_nearby_materials(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 50,
  p_category text DEFAULT NULL
)
RETURNS TABLE (
  id uuid, supplier_id uuid, name text, category text,
  price numeric, unit text, quantity numeric, location text, distance_km double precision
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path = public, extensions, pg_temp
AS $$
  WITH origin AS (
    SELECT ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography AS pt
  )
  SELECT m.id, m.supplier_id, m.name, m.category,
         m.price, m.unit, m.quantity, m.location,
         ST_Distance(m.approx_geo_point, o.pt) / 1000.0 AS distance_km
  FROM public.materials m
  CROSS JOIN origin o
  WHERE m.archived_at IS NULL
    AND m.approx_geo_point IS NOT NULL
    AND (p_category IS NULL OR m.category = p_category)
    AND (p_radius_km IS NULL OR ST_DWithin(m.approx_geo_point, o.pt, p_radius_km * 1000.0))
  ORDER BY distance_km ASC;
$$;

CREATE OR REPLACE FUNCTION public.find_nearby_equipment(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 50,
  p_category text DEFAULT NULL
)
RETURNS TABLE (
  id uuid, owner_id uuid, name text, category text,
  rental_price numeric, price_unit text, is_available boolean,
  location text, distance_km double precision
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path = public, extensions, pg_temp
AS $$
  WITH origin AS (
    SELECT ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography AS pt
  )
  SELECT e.id, e.owner_id, e.name, e.category,
         e.rental_price, e.price_unit, e.is_available, e.location,
         ST_Distance(e.approx_geo_point, o.pt) / 1000.0 AS distance_km
  FROM public.equipment e
  CROSS JOIN origin o
  WHERE e.archived_at IS NULL
    AND e.approx_geo_point IS NOT NULL
    AND (p_category IS NULL OR e.category = p_category)
    AND (p_radius_km IS NULL OR ST_DWithin(e.approx_geo_point, o.pt, p_radius_km * 1000.0))
  ORDER BY distance_km ASC;
$$;

-- ----------------------------------------------------------------------------
-- S-12: Conversation privacy & atomic DM creation
-- ----------------------------------------------------------------------------
ALTER TABLE public.conversations
  ADD COLUMN IF NOT EXISTS direct_key text;

CREATE UNIQUE INDEX IF NOT EXISTS idx_conversations_direct_key
  ON public.conversations (direct_key)
  WHERE direct_key IS NOT NULL;

DROP POLICY IF EXISTS conversations_insert_auth ON public.conversations;
DROP POLICY IF EXISTS conv_members_insert_creator ON public.conversation_members;
DROP POLICY IF EXISTS conv_members_update_own ON public.conversation_members;
DROP POLICY IF EXISTS messages_insert_member ON public.messages;
DROP POLICY IF EXISTS messages_update_sender ON public.messages;

-- Prevent moving messages between conversations or spoofing sender/timestamp
CREATE OR REPLACE FUNCTION public.protect_message_identity()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.conversation_id IS DISTINCT FROM OLD.conversation_id
     OR NEW.sender_id IS DISTINCT FROM OLD.sender_id
     OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'Message conversation_id, sender_id, and created_at are immutable.';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_messages_protect_identity ON public.messages;
CREATE TRIGGER trg_messages_protect_identity
  BEFORE UPDATE ON public.messages
  FOR EACH ROW EXECUTE FUNCTION public.protect_message_identity();

-- Active members can send & edit/soft-delete only their own messages
CREATE POLICY messages_insert_member ON public.messages
  FOR INSERT WITH CHECK (
    sender_id = auth.uid()
    AND public.is_active_account()
    AND public.is_conversation_member(conversation_id)
  );

CREATE POLICY messages_update_sender ON public.messages
  FOR UPDATE USING (
    sender_id = auth.uid()
    AND public.is_active_account()
    AND public.is_conversation_member(conversation_id)
  )
  WITH CHECK (
    sender_id = auth.uid()
    AND public.is_active_account()
    AND public.is_conversation_member(conversation_id)
  );

-- Atomic direct conversation creation (prevents duplicate DMs & unauthorized joins)
CREATE OR REPLACE FUNCTION public.get_or_create_direct_conversation(
  p_peer_id uuid,
  p_subject text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_me uuid := auth.uid();
  v_key text;
  v_conv_id uuid;
BEGIN
  IF v_me IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required.';
  END IF;

  IF p_peer_id IS NULL OR p_peer_id = v_me THEN
    RAISE EXCEPTION 'Cannot create a direct conversation with yourself.';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = p_peer_id AND account_status = 'active' AND archived_at IS NULL
  ) THEN
    RAISE EXCEPTION 'Recipient account does not exist or is inactive.';
  END IF;

  v_key := LEAST(v_me::text, p_peer_id::text) || ':' || GREATEST(v_me::text, p_peer_id::text);

  INSERT INTO public.conversations (subject, created_by, direct_key)
  VALUES (p_subject, v_me, v_key)
  ON CONFLICT (direct_key) WHERE direct_key IS NOT NULL
  DO UPDATE SET updated_at = now()
  RETURNING id INTO v_conv_id;

  INSERT INTO public.conversation_members (conversation_id, user_id)
  VALUES (v_conv_id, v_me), (v_conv_id, p_peer_id)
  ON CONFLICT (conversation_id, user_id) DO NOTHING;

  RETURN v_conv_id;
END;
$$;

-- Restrict membership updates strictly to last_read_at for active members
CREATE OR REPLACE FUNCTION public.mark_conversation_read(p_conversation_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required.';
  END IF;

  UPDATE public.conversation_members
  SET last_read_at = now()
  WHERE conversation_id = p_conversation_id
    AND user_id = auth.uid();

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Not a member of this conversation.';
  END IF;
END;
$$;

-- ----------------------------------------------------------------------------
-- S-14: Close remaining suspension bypasses (profiles, job_apps, saved_addresses)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS profiles_update_own ON public.profiles;
CREATE POLICY profiles_update_own ON public.profiles
  FOR UPDATE USING (auth.uid() = id AND public.is_active_account())
  WITH CHECK (auth.uid() = id AND public.is_active_account());

-- Guard privileged profile columns regardless of client payload
CREATE OR REPLACE FUNCTION public.protect_profile_privileged_columns()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
  IF current_setting('shilphub.allow_admin_profile_mutation', true) IS DISTINCT FROM 'true' THEN
    IF NEW.is_verified IS DISTINCT FROM OLD.is_verified
       OR NEW.account_status IS DISTINCT FROM OLD.account_status
       OR NEW.archived_at IS DISTINCT FROM OLD.archived_at
       OR NEW.email IS DISTINCT FROM OLD.email THEN
      RAISE EXCEPTION 'Protected profile fields (is_verified, account_status, archived_at, email) cannot be modified directly.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_profiles_protect_privileged ON public.profiles;
CREATE TRIGGER trg_profiles_protect_privileged
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_privileged_columns();

DROP POLICY IF EXISTS job_apps_update_contractor ON public.job_applications;
CREATE POLICY job_apps_update_contractor ON public.job_applications
  FOR UPDATE USING (
    (public.is_active_account() AND EXISTS (
      SELECT 1 FROM public.jobs j WHERE j.id = job_id AND j.contractor_id = auth.uid()
    ))
    OR public.is_super_admin()
  );

DROP POLICY IF EXISTS saved_addresses_manage_own ON public.saved_addresses;
CREATE POLICY saved_addresses_select_own ON public.saved_addresses
  FOR SELECT USING (user_id = auth.uid());
CREATE POLICY saved_addresses_write_own ON public.saved_addresses
  FOR INSERT WITH CHECK (user_id = auth.uid() AND public.is_active_account());
CREATE POLICY saved_addresses_update_own ON public.saved_addresses
  FOR UPDATE USING (user_id = auth.uid() AND public.is_active_account())
  WITH CHECK (user_id = auth.uid() AND public.is_active_account());
CREATE POLICY saved_addresses_delete_own ON public.saved_addresses
  FOR DELETE USING (user_id = auth.uid() AND public.is_active_account());

-- ----------------------------------------------------------------------------
-- Completeness invariants (worker ratings, application status, reports)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.protect_worker_metrics()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    NEW.rating := 0;
    NEW.completed_jobs := 0;
  ELSIF NOT public.is_super_admin() THEN
    NEW.rating := OLD.rating;
    NEW.completed_jobs := OLD.completed_jobs;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_worker_protect_metrics ON public.worker_profiles;
CREATE TRIGGER trg_worker_protect_metrics
  BEFORE INSERT OR UPDATE ON public.worker_profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_worker_metrics();

DROP POLICY IF EXISTS job_apps_insert_worker ON public.job_applications;
CREATE POLICY job_apps_insert_worker ON public.job_applications
  FOR INSERT WITH CHECK (
    public.is_active_account()
    AND public.has_role(auth.uid(), 'worker')
    AND status = 'pending'
    AND EXISTS (
      SELECT 1 FROM public.worker_profiles wp
      WHERE wp.id = worker_id AND wp.profile_id = auth.uid()
    )
  );

CREATE OR REPLACE FUNCTION public.protect_job_application_identity()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.job_id IS DISTINCT FROM OLD.job_id
     OR NEW.worker_id IS DISTINCT FROM OLD.worker_id THEN
    RAISE EXCEPTION 'Cannot change job_id or worker_id on an existing job application.';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_job_apps_protect_identity ON public.job_applications;
CREATE TRIGGER trg_job_apps_protect_identity
  BEFORE UPDATE ON public.job_applications
  FOR EACH ROW EXECUTE FUNCTION public.protect_job_application_identity();

DROP POLICY IF EXISTS reports_insert_auth ON public.reports;
CREATE POLICY reports_insert_auth ON public.reports
  FOR INSERT WITH CHECK (
    reporter_id = auth.uid()
    AND public.is_active_account()
    AND status = 'open'
    AND reviewed_by IS NULL
    AND resolved_at IS NULL
    AND resolution_note IS NULL
  );

-- ----------------------------------------------------------------------------
-- S-15, S-16, S-17, S-21: Hardened order & rental columns & RPCs
-- ----------------------------------------------------------------------------
ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS stock_restored_at timestamptz,
  ADD COLUMN IF NOT EXISTS idempotency_key text;

CREATE UNIQUE INDEX IF NOT EXISTS idx_orders_buyer_idempotency
  ON public.orders (buyer_id, idempotency_key)
  WHERE idempotency_key IS NOT NULL;

ALTER TABLE public.rentals
  ADD COLUMN IF NOT EXISTS rental_price_snapshot numeric(12, 2),
  ADD COLUMN IF NOT EXISTS idempotency_key text;

CREATE UNIQUE INDEX IF NOT EXISTS idx_rentals_renter_idempotency
  ON public.rentals (renter_id, idempotency_key)
  WHERE idempotency_key IS NOT NULL;

-- Replace place_material_order with idempotency, active provider check & 3-decimal guard
CREATE OR REPLACE FUNCTION public.place_material_order(
  p_material_id uuid,
  p_quantity numeric,
  p_fulfillment_method text,
  p_destination_address text,
  p_destination_lat double precision DEFAULT NULL,
  p_destination_lng double precision DEFAULT NULL,
  p_idempotency_key text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_buyer_id uuid := auth.uid();
  v_material public.materials%ROWTYPE;
  v_order_id uuid;
  v_total numeric(14, 2);
BEGIN
  IF v_buyer_id IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required to place an order.';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT id INTO v_order_id
    FROM public.orders
    WHERE buyer_id = v_buyer_id AND idempotency_key = p_idempotency_key;
    IF FOUND THEN
      RETURN v_order_id;
    END IF;
  END IF;

  IF p_fulfillment_method NOT IN ('pickup', 'delivery') THEN
    RAISE EXCEPTION 'Invalid fulfillment method: %', p_fulfillment_method;
  END IF;

  IF p_quantity IS NULL OR p_quantity <= 0 OR p_quantity <> round(p_quantity, 3) THEN
    RAISE EXCEPTION 'Quantity must be positive with at most 3 decimal places.';
  END IF;

  SELECT m.* INTO v_material
  FROM public.materials m
  JOIN public.profiles p ON p.id = m.supplier_id
  WHERE m.id = p_material_id
    AND m.archived_at IS NULL
    AND p.account_status = 'active'
    AND p.archived_at IS NULL
  FOR UPDATE OF m;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Material not found, archived, or supplier is suspended.';
  END IF;

  IF v_material.supplier_id = v_buyer_id THEN
    RAISE EXCEPTION 'Suppliers cannot order their own material listing.';
  END IF;

  IF v_material.quantity < p_quantity THEN
    RAISE EXCEPTION 'Insufficient stock: requested %, available %.', p_quantity, v_material.quantity;
  END IF;

  v_total := round(v_material.price * p_quantity, 2);

  UPDATE public.materials
  SET quantity = quantity - p_quantity
  WHERE id = p_material_id;

  INSERT INTO public.orders (
    buyer_id, supplier_id, total_amount, status, fulfillment_method,
    delivery_location, origin_address, origin_latitude, origin_longitude,
    destination_address, destination_latitude, destination_longitude,
    idempotency_key
  ) VALUES (
    v_buyer_id, v_material.supplier_id, v_total, 'pending', p_fulfillment_method,
    p_destination_address, COALESCE(v_material.warehouse_address, v_material.location),
    v_material.latitude, v_material.longitude,
    p_destination_address, p_destination_lat, p_destination_lng,
    p_idempotency_key
  )
  RETURNING id INTO v_order_id;

  INSERT INTO public.order_items (order_id, material_id, quantity, unit, unit_price)
  VALUES (v_order_id, v_material.id, p_quantity, v_material.unit, v_material.price);

  RETURN v_order_id;
END;
$$;

-- S-16 & S-17: Explicit order state machine + one-time atomic stock restoration
CREATE OR REPLACE FUNCTION public.update_order_status(
  p_order_id uuid,
  p_new_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_actor uuid := auth.uid();
  v_order public.orders%ROWTYPE;
  v_item record;
BEGIN
  IF v_actor IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required.';
  END IF;

  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found.';
  END IF;

  -- Strict forward state machine
  IF v_order.status IN ('delivered', 'cancelled') THEN
    RAISE EXCEPTION 'Order in terminal status % cannot transition.', v_order.status;
  END IF;

  IF p_new_status = 'cancelled' THEN
    IF v_actor <> v_order.buyer_id AND v_actor <> v_order.supplier_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Not authorized to cancel this order.';
    END IF;
    IF v_order.status NOT IN ('pending', 'confirmed') THEN
      RAISE EXCEPTION 'Cannot cancel an order in status %.', v_order.status;
    END IF;
  ELSIF v_order.status = 'pending' AND p_new_status = 'confirmed' THEN
    IF v_actor <> v_order.supplier_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Only supplier or super_admin can confirm.';
    END IF;
  ELSIF v_order.status = 'confirmed' AND p_new_status = 'dispatched' THEN
    IF v_actor <> v_order.supplier_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Only supplier or super_admin can dispatch.';
    END IF;
  ELSIF v_order.status = 'dispatched' AND p_new_status = 'delivered' THEN
    IF v_actor <> v_order.supplier_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Only supplier or super_admin can mark delivered.';
    END IF;
  ELSE
    RAISE EXCEPTION 'Invalid order transition: % -> %.', v_order.status, p_new_status;
  END IF;

  -- One-time deadlock-safe stock restoration on cancellation (S-17)
  IF p_new_status = 'cancelled' AND v_order.stock_restored_at IS NULL THEN
    FOR v_item IN
      SELECT oi.material_id, oi.quantity
      FROM public.order_items oi
      WHERE oi.order_id = p_order_id
      ORDER BY oi.material_id
    LOOP
      PERFORM 1 FROM public.materials WHERE id = v_item.material_id FOR UPDATE;
      UPDATE public.materials
      SET quantity = quantity + v_item.quantity
      WHERE id = v_item.material_id;
    END LOOP;

    UPDATE public.orders
    SET status = p_new_status, stock_restored_at = now()
    WHERE id = p_order_id;
  ELSE
    UPDATE public.orders SET status = p_new_status WHERE id = p_order_id;
  END IF;

  IF public.is_super_admin() AND v_actor <> v_order.supplier_id AND v_actor <> v_order.buyer_id THEN
    INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
    VALUES (v_actor, 'order_status_override', 'order', p_order_id::text, v_order.status || ' -> ' || p_new_status);
  END IF;
END;
$$;

-- S-15 & S-21: Server-computed billable duration (CEIL rounding) + idempotency
CREATE OR REPLACE FUNCTION public.request_equipment_rental(
  p_equipment_id uuid,
  p_start_date timestamptz,
  p_end_date timestamptz,
  p_fulfillment_method text,
  p_destination_address text,
  p_destination_lat double precision DEFAULT NULL,
  p_destination_lng double precision DEFAULT NULL,
  p_idempotency_key text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_renter_id uuid := auth.uid();
  v_equipment public.equipment%ROWTYPE;
  v_seconds double precision;
  v_units integer;
  v_estimated numeric(14, 2);
  v_rental_id uuid;
BEGIN
  IF v_renter_id IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required to request a rental.';
  END IF;

  IF p_idempotency_key IS NOT NULL THEN
    SELECT id INTO v_rental_id
    FROM public.rentals
    WHERE renter_id = v_renter_id AND idempotency_key = p_idempotency_key;
    IF FOUND THEN
      RETURN v_rental_id;
    END IF;
  END IF;

  IF p_end_date <= p_start_date THEN
    RAISE EXCEPTION 'Rental end date must be after start date.';
  END IF;

  IF p_fulfillment_method NOT IN ('pickup', 'delivery') THEN
    RAISE EXCEPTION 'Invalid fulfillment method: %', p_fulfillment_method;
  END IF;

  SELECT e.* INTO v_equipment
  FROM public.equipment e
  JOIN public.profiles p ON p.id = e.owner_id
  WHERE e.id = p_equipment_id
    AND e.archived_at IS NULL
    AND e.is_available = true
    AND p.account_status = 'active'
    AND p.archived_at IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Equipment not found, unavailable, archived, or owner suspended.';
  END IF;

  IF v_equipment.owner_id = v_renter_id THEN
    RAISE EXCEPTION 'Owners cannot rent their own equipment.';
  END IF;

  -- Server-calculated billable duration (CEIL to next full unit, min 1)
  v_seconds := EXTRACT(EPOCH FROM (p_end_date - p_start_date));
  v_units := CASE v_equipment.price_unit
    WHEN 'hourly' THEN GREATEST(1, CEIL(v_seconds / 3600.0)::integer)
    WHEN 'daily'  THEN GREATEST(1, CEIL(v_seconds / 86400.0)::integer)
    WHEN 'weekly' THEN GREATEST(1, CEIL(v_seconds / 604800.0)::integer)
  END;

  v_estimated := round(v_equipment.rental_price * v_units, 2);

  INSERT INTO public.rentals (
    equipment_id, renter_id, owner_id, start_date, end_date,
    price_unit, duration_units, rental_price_snapshot, estimated_amount,
    status, fulfillment_method, location,
    origin_address, origin_latitude, origin_longitude,
    destination_address, destination_latitude, destination_longitude,
    idempotency_key
  ) VALUES (
    v_equipment.id, v_renter_id, v_equipment.owner_id, p_start_date, p_end_date,
    v_equipment.price_unit, v_units, v_equipment.rental_price, v_estimated,
    'requested', p_fulfillment_method, p_destination_address,
    COALESCE(v_equipment.yard_address, v_equipment.location),
    v_equipment.latitude, v_equipment.longitude,
    p_destination_address, p_destination_lat, p_destination_lng,
    p_idempotency_key
  )
  RETURNING id INTO v_rental_id;

  RETURN v_rental_id;
END;
$$;

-- S-16: Strict rental state machine + GiST overlap translation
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
BEGIN
  IF v_actor IS NULL OR NOT public.is_active_account() THEN
    RAISE EXCEPTION 'Active authenticated account required.';
  END IF;

  SELECT * INTO v_rental FROM public.rentals WHERE id = p_rental_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Rental not found.';
  END IF;

  IF v_rental.status IN ('completed', 'cancelled') THEN
    RAISE EXCEPTION 'Rental in terminal status % cannot transition.', v_rental.status;
  END IF;

  IF p_new_status = 'cancelled' THEN
    IF v_actor <> v_rental.renter_id AND v_actor <> v_rental.owner_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Not authorized to cancel/reject this rental.';
    END IF;
    IF v_rental.status NOT IN ('requested', 'approved') THEN
      RAISE EXCEPTION 'Cannot cancel an active rental in status %.', v_rental.status;
    END IF;
  ELSIF v_rental.status = 'requested' AND p_new_status = 'approved' THEN
    IF v_actor <> v_rental.owner_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Only owner or super_admin can approve.';
    END IF;
  ELSIF v_rental.status = 'approved' AND p_new_status = 'active' THEN
    IF v_actor <> v_rental.owner_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Only owner or super_admin can activate.';
    END IF;
  ELSIF v_rental.status = 'active' AND p_new_status = 'completed' THEN
    IF v_actor <> v_rental.owner_id AND NOT public.is_super_admin() THEN
      RAISE EXCEPTION 'Only owner or super_admin can complete.';
    END IF;
  ELSE
    RAISE EXCEPTION 'Invalid rental transition: % -> %.', v_rental.status, p_new_status;
  END IF;

  BEGIN
    UPDATE public.rentals SET status = p_new_status WHERE id = p_rental_id;
  EXCEPTION
    WHEN exclusion_violation THEN
      RAISE EXCEPTION 'Booking conflict: equipment already approved or active during those dates.';
  END;

  IF public.is_super_admin() AND v_actor <> v_rental.owner_id AND v_actor <> v_rental.renter_id THEN
    INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
    VALUES (v_actor, 'rental_status_override', 'rental', p_rental_id::text, v_rental.status || ' -> ' || p_new_status);
  END IF;
END;
$$;

-- ----------------------------------------------------------------------------
-- S-19: Trusted audited Super Admin RPCs + last-active-admin advisory lock
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS user_roles_manage_admin ON public.user_roles;
DROP POLICY IF EXISTS profiles_update_admin ON public.profiles;

-- Block unrestricted client-generated audit events
REVOKE ALL ON FUNCTION public.log_admin_event(text, text, text, text, jsonb) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.admin_assign_role(p_user_id uuid, p_role text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Super Admin privilege required.';
  END IF;

  IF p_role NOT IN ('contractor', 'worker', 'supplier', 'equipment_owner', 'super_admin') THEN
    RAISE EXCEPTION 'Invalid role: %', p_role;
  END IF;

  INSERT INTO public.user_roles (user_id, role, assigned_by)
  VALUES (p_user_id, p_role, auth.uid())
  ON CONFLICT (user_id, role) DO NOTHING;

  INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
  VALUES (auth.uid(), 'assign_role', 'user_role', p_user_id::text, 'Assigned role ' || p_role);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_revoke_role(p_user_id uuid, p_role text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_active_admins integer;
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Super Admin privilege required.';
  END IF;

  IF p_role = 'super_admin' THEN
    PERFORM pg_advisory_xact_lock(hashtext('shilphub_super_admin_guard'));
    SELECT COUNT(*) INTO v_active_admins
    FROM public.user_roles ur
    JOIN public.profiles p ON p.id = ur.user_id
    WHERE ur.role = 'super_admin'
      AND p.account_status = 'active'
      AND p.archived_at IS NULL
      AND ur.user_id <> p_user_id;

    IF v_active_admins < 1 THEN
      RAISE EXCEPTION 'Cannot remove the last active Super Admin.';
    END IF;
  END IF;

  DELETE FROM public.user_roles WHERE user_id = p_user_id AND role = p_role;

  INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
  VALUES (auth.uid(), 'revoke_role', 'user_role', p_user_id::text, 'Revoked role ' || p_role);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_account_status(
  p_user_id uuid,
  p_status text,
  p_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_other_active_admins integer;
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Super Admin privilege required.';
  END IF;

  IF p_status NOT IN ('active', 'pending_verification', 'suspended') THEN
    RAISE EXCEPTION 'Invalid account_status: %', p_status;
  END IF;

  IF p_status <> 'active' AND EXISTS (
    SELECT 1 FROM public.user_roles WHERE user_id = p_user_id AND role = 'super_admin'
  ) THEN
    PERFORM pg_advisory_xact_lock(hashtext('shilphub_super_admin_guard'));
    SELECT COUNT(*) INTO v_other_active_admins
    FROM public.user_roles ur
    JOIN public.profiles p ON p.id = ur.user_id
    WHERE ur.role = 'super_admin'
      AND p.account_status = 'active'
      AND p.archived_at IS NULL
      AND ur.user_id <> p_user_id;

    IF v_other_active_admins < 1 THEN
      RAISE EXCEPTION 'Cannot suspend the last active Super Admin.';
    END IF;
  END IF;

  PERFORM set_config('shilphub.allow_admin_profile_mutation', 'true', true);
  UPDATE public.profiles SET account_status = p_status WHERE id = p_user_id;

  INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
  VALUES (
    auth.uid(),
    'set_account_status',
    'profile',
    p_user_id::text,
    'Status -> ' || p_status || COALESCE(' (' || p_reason || ')', '')
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_verification(
  p_user_id uuid,
  p_verified boolean,
  p_note text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Super Admin privilege required.';
  END IF;

  PERFORM set_config('shilphub.allow_admin_profile_mutation', 'true', true);
  UPDATE public.profiles SET is_verified = p_verified WHERE id = p_user_id;

  INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
  VALUES (
    auth.uid(),
    'set_verification',
    'profile',
    p_user_id::text,
    'is_verified -> ' || p_verified::text || COALESCE(' (' || p_note || ')', '')
  );
END;
$$;

-- Drop old overloads from 005/006 so only hardened signatures exist
DROP FUNCTION IF EXISTS public.place_material_order(uuid, numeric, text, text, double precision, double precision);
DROP FUNCTION IF EXISTS public.request_equipment_rental(uuid, timestamptz, timestamptz, integer, text, text, double precision, double precision);

-- Explicit EXECUTE grants (S-20)
REVOKE ALL ON FUNCTION public.get_or_create_direct_conversation(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_or_create_direct_conversation(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.mark_conversation_read(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.mark_conversation_read(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.place_material_order(uuid, numeric, text, text, double precision, double precision, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.place_material_order(uuid, numeric, text, text, double precision, double precision, text) TO authenticated;
REVOKE ALL ON FUNCTION public.update_order_status(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_order_status(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.request_equipment_rental(uuid, timestamptz, timestamptz, text, text, double precision, double precision, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_equipment_rental(uuid, timestamptz, timestamptz, text, text, double precision, double precision, text) TO authenticated;
REVOKE ALL ON FUNCTION public.update_rental_status(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_rental_status(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_assign_role(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_assign_role(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_revoke_role(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_revoke_role(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_set_account_status(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_account_status(uuid, text, text) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_set_verification(uuid, boolean, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_verification(uuid, boolean, text) TO authenticated;
