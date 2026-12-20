-- ============================================================================
-- ShilpHub Phase 4 — Migration 005: PostGIS Nearby RPCs & Atomic Functions
-- ============================================================================
-- Nearby RPCs return straight-line PostGIS geography distance in kilometres.
-- Actual road distance & duration are computed separately via Edge Functions.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.find_nearby_workers(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 50,
  p_skill text DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  profile_id uuid,
  skills text[],
  experience_years integer,
  expected_wage numeric,
  wage_unit text,
  location text,
  is_available boolean,
  distance_km double precision
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  WITH origin AS (
    SELECT ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography AS pt
  )
  SELECT
    wp.id,
    wp.profile_id,
    wp.skills,
    wp.experience_years,
    wp.expected_wage,
    wp.wage_unit,
    wp.location,
    wp.is_available,
    ST_Distance(wp.geo_point, o.pt) / 1000.0 AS distance_km
  FROM public.worker_profiles wp
  CROSS JOIN origin o
  WHERE wp.archived_at IS NULL
    AND wp.geo_point IS NOT NULL
    AND (p_skill IS NULL OR p_skill = ANY(wp.skills))
    AND (p_radius_km IS NULL OR ST_DWithin(wp.geo_point, o.pt, p_radius_km * 1000.0))
  ORDER BY distance_km ASC;
$$;

CREATE OR REPLACE FUNCTION public.find_nearby_jobs(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 50,
  p_skill text DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  contractor_id uuid,
  title text,
  required_skills text[],
  salary numeric,
  salary_unit text,
  location text,
  workers_required integer,
  status text,
  distance_km double precision
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  WITH origin AS (
    SELECT ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography AS pt
  )
  SELECT
    j.id,
    j.contractor_id,
    j.title,
    j.required_skills,
    j.salary,
    j.salary_unit,
    j.location,
    j.workers_required,
    j.status,
    ST_Distance(j.geo_point, o.pt) / 1000.0 AS distance_km
  FROM public.jobs j
  CROSS JOIN origin o
  WHERE j.archived_at IS NULL
    AND j.status = 'open'
    AND j.geo_point IS NOT NULL
    AND (p_skill IS NULL OR p_skill = ANY(j.required_skills))
    AND (p_radius_km IS NULL OR ST_DWithin(j.geo_point, o.pt, p_radius_km * 1000.0))
  ORDER BY distance_km ASC;
$$;

CREATE OR REPLACE FUNCTION public.find_nearby_materials(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 50,
  p_category text DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  supplier_id uuid,
  name text,
  category text,
  price numeric,
  unit text,
  quantity numeric,
  location text,
  distance_km double precision
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  WITH origin AS (
    SELECT ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography AS pt
  )
  SELECT
    m.id,
    m.supplier_id,
    m.name,
    m.category,
    m.price,
    m.unit,
    m.quantity,
    m.location,
    ST_Distance(m.geo_point, o.pt) / 1000.0 AS distance_km
  FROM public.materials m
  CROSS JOIN origin o
  WHERE m.archived_at IS NULL
    AND m.geo_point IS NOT NULL
    AND (p_category IS NULL OR m.category = p_category)
    AND (p_radius_km IS NULL OR ST_DWithin(m.geo_point, o.pt, p_radius_km * 1000.0))
  ORDER BY distance_km ASC;
$$;

CREATE OR REPLACE FUNCTION public.find_nearby_equipment(
  p_lat double precision,
  p_lng double precision,
  p_radius_km double precision DEFAULT 50,
  p_category text DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  owner_id uuid,
  name text,
  category text,
  rental_price numeric,
  price_unit text,
  is_available boolean,
  location text,
  distance_km double precision
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  WITH origin AS (
    SELECT ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography AS pt
  )
  SELECT
    e.id,
    e.owner_id,
    e.name,
    e.category,
    e.rental_price,
    e.price_unit,
    e.is_available,
    e.location,
    ST_Distance(e.geo_point, o.pt) / 1000.0 AS distance_km
  FROM public.equipment e
  CROSS JOIN origin o
  WHERE e.archived_at IS NULL
    AND e.geo_point IS NOT NULL
    AND (p_category IS NULL OR e.category = p_category)
    AND (p_radius_km IS NULL OR ST_DWithin(e.geo_point, o.pt, p_radius_km * 1000.0))
  ORDER BY distance_km ASC;
$$;

-- ----------------------------------------------------------------------------
-- Atomic material order placement with row locking & stock deduction
-- ----------------------------------------------------------------------------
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

  IF v_material.quantity < p_quantity THEN
    RAISE EXCEPTION 'Insufficient stock: requested %, available %.', p_quantity, v_material.quantity;
  END IF;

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

-- ----------------------------------------------------------------------------
-- Audited Super Admin action logger
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.log_admin_event(
  p_action text,
  p_target_type text,
  p_target_id text,
  p_summary text DEFAULT NULL,
  p_metadata jsonb DEFAULT '{}'::jsonb
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_log_id uuid;
BEGIN
  IF NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Only super_admin can write administrative audit logs.';
  END IF;

  INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary, metadata)
  VALUES (auth.uid(), p_action, p_target_type, p_target_id, p_summary, COALESCE(p_metadata, '{}'::jsonb))
  RETURNING id INTO v_log_id;

  RETURN v_log_id;
END;
$$;
