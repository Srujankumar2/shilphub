-- ============================================================================
-- ShilpHub Phase 4 — Migration 002: Core Tables (16 Approved Tables)
-- ============================================================================
-- Matches Flutter models in lib/models/*.dart and enums in app_enums.dart.
-- Key conventions:
--   * UUID primary keys
--   * snake_case columns
--   * numeric for currency and quantities
--   * materials.quantity for available stock
--   * equipment.rental_price and equipment.price_unit (hourly/daily/weekly)
--   * Immutable location snapshots on orders and rentals
--   * Soft delete via archived_at where history must be preserved
-- ============================================================================

-- 1. profiles (id mirrors auth.users.id)
CREATE TABLE public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name text NOT NULL CHECK (char_length(trim(full_name)) >= 2),
  email text NOT NULL UNIQUE,
  phone_number text NOT NULL DEFAULT '',
  location text NOT NULL DEFAULT '',
  company_name text,
  bio text,
  avatar_url text,
  account_status text NOT NULL DEFAULT 'active'
    CHECK (account_status IN ('active', 'pending_verification', 'suspended')),
  is_verified boolean NOT NULL DEFAULT false,
  latitude double precision,
  longitude double precision,
  geo_point geography(Point, 4326),
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT profiles_lat_range CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
  CONSTRAINT profiles_lng_range CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
  CONSTRAINT profiles_coord_pair CHECK ((latitude IS NULL) = (longitude IS NULL))
);

-- 2. user_roles (authoritative role source; prevents self-elevation)
CREATE TABLE public.user_roles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN (
    'contractor',
    'worker',
    'supplier',
    'equipment_owner',
    'super_admin'
  )),
  assigned_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  assigned_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT user_roles_unique UNIQUE (user_id, role)
);

-- 3. worker_profiles
CREATE TABLE public.worker_profiles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  profile_id uuid NOT NULL UNIQUE REFERENCES public.profiles(id) ON DELETE CASCADE,
  skills text[] NOT NULL DEFAULT '{}' CHECK (array_length(skills, 1) IS NULL OR array_length(skills, 1) <= 20),
  experience_years integer NOT NULL DEFAULT 0 CHECK (experience_years >= 0 AND experience_years <= 80),
  expected_wage numeric(12, 2) NOT NULL DEFAULT 0 CHECK (expected_wage >= 0),
  wage_unit text NOT NULL DEFAULT 'day' CHECK (wage_unit IN ('hour', 'day', 'week', 'month')),
  location text NOT NULL DEFAULT '',
  service_radius_km integer NOT NULL DEFAULT 25 CHECK (service_radius_km > 0 AND service_radius_km <= 500),
  is_available boolean NOT NULL DEFAULT true,
  bio text,
  rating numeric(3, 2) NOT NULL DEFAULT 0 CHECK (rating >= 0 AND rating <= 5),
  completed_jobs integer NOT NULL DEFAULT 0 CHECK (completed_jobs >= 0),
  latitude double precision,
  longitude double precision,
  geo_point geography(Point, 4326),
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT worker_profiles_lat_range CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
  CONSTRAINT worker_profiles_lng_range CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
  CONSTRAINT worker_profiles_coord_pair CHECK ((latitude IS NULL) = (longitude IS NULL))
);

-- 4. jobs
CREATE TABLE public.jobs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  contractor_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  title text NOT NULL CHECK (char_length(trim(title)) >= 3),
  description text NOT NULL DEFAULT '',
  required_skills text[] NOT NULL DEFAULT '{}',
  salary numeric(12, 2) NOT NULL CHECK (salary > 0),
  salary_unit text NOT NULL DEFAULT 'day' CHECK (salary_unit IN ('hour', 'day', 'week', 'month')),
  location text NOT NULL,
  workers_required integer NOT NULL DEFAULT 1 CHECK (workers_required > 0),
  start_date date NOT NULL,
  duration text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'in_progress', 'closed')),
  latitude double precision,
  longitude double precision,
  geo_point geography(Point, 4326),
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT jobs_lat_range CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
  CONSTRAINT jobs_lng_range CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
  CONSTRAINT jobs_coord_pair CHECK ((latitude IS NULL) = (longitude IS NULL))
);

-- 5. job_applications
CREATE TABLE public.job_applications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  job_id uuid NOT NULL REFERENCES public.jobs(id) ON DELETE CASCADE,
  worker_id uuid NOT NULL REFERENCES public.worker_profiles(id) ON DELETE CASCADE,
  cover_note text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'shortlisted', 'accepted', 'rejected')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT job_applications_unique UNIQUE (job_id, worker_id)
);

-- 6. materials (column `quantity` strictly tracks available stock)
CREATE TABLE public.materials (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  supplier_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  name text NOT NULL CHECK (char_length(trim(name)) >= 2),
  category text NOT NULL,
  description text NOT NULL DEFAULT '',
  price numeric(12, 2) NOT NULL CHECK (price > 0),
  unit text NOT NULL,
  quantity numeric(14, 3) NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  location text NOT NULL,
  warehouse_address text,
  image_url text,
  latitude double precision,
  longitude double precision,
  geo_point geography(Point, 4326),
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT materials_lat_range CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
  CONSTRAINT materials_lng_range CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
  CONSTRAINT materials_coord_pair CHECK ((latitude IS NULL) = (longitude IS NULL))
);

-- 7. equipment (columns `rental_price` and `price_unit` strictly enforced)
CREATE TABLE public.equipment (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  name text NOT NULL CHECK (char_length(trim(name)) >= 2),
  category text NOT NULL,
  description text NOT NULL DEFAULT '',
  rental_price numeric(12, 2) NOT NULL CHECK (rental_price > 0),
  price_unit text NOT NULL CHECK (price_unit IN ('hourly', 'daily', 'weekly')),
  is_available boolean NOT NULL DEFAULT true,
  location text NOT NULL,
  yard_address text,
  image_url text,
  latitude double precision,
  longitude double precision,
  geo_point geography(Point, 4326),
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT equipment_lat_range CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
  CONSTRAINT equipment_lng_range CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180),
  CONSTRAINT equipment_coord_pair CHECK ((latitude IS NULL) = (longitude IS NULL))
);

-- 8. orders (immutable origin/destination location snapshot)
CREATE TABLE public.orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  buyer_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  supplier_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  total_amount numeric(14, 2) NOT NULL CHECK (total_amount >= 0),
  delivery_charge numeric(12, 2) CHECK (delivery_charge IS NULL OR delivery_charge >= 0),
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'confirmed', 'dispatched', 'delivered', 'cancelled')),
  fulfillment_method text NOT NULL DEFAULT 'delivery'
    CHECK (fulfillment_method IN ('pickup', 'delivery')),
  delivery_location text NOT NULL,
  origin_address text NOT NULL,
  origin_latitude double precision,
  origin_longitude double precision,
  destination_address text NOT NULL,
  destination_latitude double precision,
  destination_longitude double precision,
  road_distance_km numeric(10, 2) CHECK (road_distance_km IS NULL OR road_distance_km >= 0),
  estimated_duration_minutes integer CHECK (estimated_duration_minutes IS NULL OR estimated_duration_minutes >= 0),
  route_calculated_at timestamptz,
  route_geometry jsonb,
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT orders_origin_lat CHECK (origin_latitude IS NULL OR origin_latitude BETWEEN -90 AND 90),
  CONSTRAINT orders_origin_lng CHECK (origin_longitude IS NULL OR origin_longitude BETWEEN -180 AND 180),
  CONSTRAINT orders_origin_pair CHECK ((origin_latitude IS NULL) = (origin_longitude IS NULL)),
  CONSTRAINT orders_dest_lat CHECK (destination_latitude IS NULL OR destination_latitude BETWEEN -90 AND 90),
  CONSTRAINT orders_dest_lng CHECK (destination_longitude IS NULL OR destination_longitude BETWEEN -180 AND 180),
  CONSTRAINT orders_dest_pair CHECK ((destination_latitude IS NULL) = (destination_longitude IS NULL))
);

-- 9. order_items
CREATE TABLE public.order_items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  material_id uuid NOT NULL REFERENCES public.materials(id) ON DELETE RESTRICT,
  quantity numeric(14, 3) NOT NULL CHECK (quantity > 0),
  unit text NOT NULL,
  unit_price numeric(12, 2) NOT NULL CHECK (unit_price >= 0),
  line_total numeric(14, 2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 10. rentals (immutable location snapshot + GiST anti-overlap constraint)
CREATE TABLE public.rentals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  equipment_id uuid NOT NULL REFERENCES public.equipment(id) ON DELETE RESTRICT,
  renter_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  owner_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  start_date timestamptz NOT NULL,
  end_date timestamptz NOT NULL,
  price_unit text NOT NULL CHECK (price_unit IN ('hourly', 'daily', 'weekly')),
  duration_units integer NOT NULL CHECK (duration_units > 0),
  estimated_amount numeric(14, 2) NOT NULL CHECK (estimated_amount >= 0),
  transportation_charge numeric(12, 2) CHECK (transportation_charge IS NULL OR transportation_charge >= 0),
  status text NOT NULL DEFAULT 'requested'
    CHECK (status IN ('requested', 'approved', 'active', 'completed', 'cancelled')),
  fulfillment_method text NOT NULL DEFAULT 'pickup'
    CHECK (fulfillment_method IN ('pickup', 'delivery')),
  location text NOT NULL,
  origin_address text NOT NULL,
  origin_latitude double precision,
  origin_longitude double precision,
  destination_address text NOT NULL,
  destination_latitude double precision,
  destination_longitude double precision,
  road_distance_km numeric(10, 2) CHECK (road_distance_km IS NULL OR road_distance_km >= 0),
  estimated_duration_minutes integer CHECK (estimated_duration_minutes IS NULL OR estimated_duration_minutes >= 0),
  route_calculated_at timestamptz,
  route_geometry jsonb,
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT rentals_valid_range CHECK (end_date > start_date),
  CONSTRAINT rentals_origin_lat CHECK (origin_latitude IS NULL OR origin_latitude BETWEEN -90 AND 90),
  CONSTRAINT rentals_origin_lng CHECK (origin_longitude IS NULL OR origin_longitude BETWEEN -180 AND 180),
  CONSTRAINT rentals_origin_pair CHECK ((origin_latitude IS NULL) = (origin_longitude IS NULL)),
  CONSTRAINT rentals_dest_lat CHECK (destination_latitude IS NULL OR destination_latitude BETWEEN -90 AND 90),
  CONSTRAINT rentals_dest_lng CHECK (destination_longitude IS NULL OR destination_longitude BETWEEN -180 AND 180),
  CONSTRAINT rentals_dest_pair CHECK ((destination_latitude IS NULL) = (destination_longitude IS NULL)),
  -- Prevents double-booking approved or active rentals on the same equipment
  CONSTRAINT rentals_no_active_overlap EXCLUDE USING gist (
    equipment_id WITH =,
    tstzrange(start_date, end_date, '[)') WITH &&
  ) WHERE (status IN ('approved', 'active'))
);

-- 11. conversations
CREATE TABLE public.conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  subject text,
  created_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 12. conversation_members
CREATE TABLE public.conversation_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  last_read_at timestamptz,
  joined_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT conversation_members_unique UNIQUE (conversation_id, user_id)
);

-- 13. messages
CREATE TABLE public.messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  body text NOT NULL CHECK (char_length(trim(body)) > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  edited_at timestamptz,
  deleted_at timestamptz
);

-- 14. saved_addresses (strictly private to owning user)
CREATE TABLE public.saved_addresses (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  label text NOT NULL CHECK (char_length(trim(label)) >= 1),
  address_type text NOT NULL CHECK (address_type IN ('delivery', 'construction_site')),
  formatted_address text NOT NULL,
  city text NOT NULL DEFAULT '',
  latitude double precision NOT NULL CHECK (latitude BETWEEN -90 AND 90),
  longitude double precision NOT NULL CHECK (longitude BETWEEN -180 AND 180),
  geo_point geography(Point, 4326),
  is_default boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 15. reports (content & account moderation queue)
CREATE TABLE public.reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  target_type text NOT NULL CHECK (target_type IN (
    'profile', 'worker_profile', 'job', 'material', 'equipment', 'message'
  )),
  target_id uuid NOT NULL,
  reason text NOT NULL CHECK (char_length(trim(reason)) >= 5),
  status text NOT NULL DEFAULT 'open'
    CHECK (status IN ('open', 'reviewing', 'resolved', 'dismissed')),
  reviewed_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  resolution_note text,
  resolved_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 16. audit_logs (append-only; never stores passwords or tokens)
CREATE TABLE public.audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  action text NOT NULL,
  target_type text NOT NULL,
  target_id text NOT NULL,
  summary text,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);
