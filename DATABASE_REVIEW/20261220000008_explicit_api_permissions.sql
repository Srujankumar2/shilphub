-- ============================================================================
-- ShilpHub Phase 5 — Migration 008: Explicit Least-Privilege API Permissions
-- ============================================================================
-- Needed when Supabase disables automatic Data API grants on new tables.
-- Fixes staging error: ERROR 42501: permission denied for table rentals
-- while strictly preserving ALL RLS policies, column-level privacy,
-- administrative locks, and RPC-only write boundaries across all 16 tables.
--
-- NEVER run against production until verified on shilphub-staging.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Schema usage (never expose `private` schema to API roles)
-- ----------------------------------------------------------------------------
GRANT USAGE ON SCHEMA public TO anon, authenticated;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;

-- ----------------------------------------------------------------------------
-- Reset all table grants first for clean least-privilege baseline
-- ----------------------------------------------------------------------------
REVOKE ALL ON TABLE
  public.profiles,
  public.user_roles,
  public.worker_profiles,
  public.jobs,
  public.job_applications,
  public.materials,
  public.equipment,
  public.orders,
  public.order_items,
  public.rentals,
  public.conversations,
  public.conversation_members,
  public.messages,
  public.saved_addresses,
  public.reports,
  public.audit_logs
  FROM PUBLIC, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 1. profiles (no anon access; own/admin via RLS; privileged cols protected)
-- ----------------------------------------------------------------------------
GRANT SELECT ON TABLE public.profiles TO authenticated;
GRANT UPDATE (
  full_name, phone_number, location, company_name, bio, avatar_url,
  latitude, longitude
) ON TABLE public.profiles TO authenticated;

-- ----------------------------------------------------------------------------
-- 2. user_roles (read-only own/admin; writes strictly via audited admin RPCs)
-- ----------------------------------------------------------------------------
GRANT SELECT ON TABLE public.user_roles TO authenticated;

-- ----------------------------------------------------------------------------
-- 3. worker_profiles (public safe columns only; exact coords/geo_point hidden)
-- ----------------------------------------------------------------------------
GRANT SELECT (
  id, profile_id, skills, experience_years, expected_wage, wage_unit,
  location, service_radius_km, is_available, bio, rating, completed_jobs,
  approx_latitude, approx_longitude, approx_geo_point, archived_at, created_at, updated_at
) ON TABLE public.worker_profiles TO anon, authenticated;

GRANT INSERT (
  profile_id, skills, experience_years, expected_wage, wage_unit, location,
  service_radius_km, is_available, bio, latitude, longitude, archived_at
) ON TABLE public.worker_profiles TO authenticated;

GRANT UPDATE (
  skills, experience_years, expected_wage, wage_unit, location,
  service_radius_km, is_available, bio, latitude, longitude, archived_at
) ON TABLE public.worker_profiles TO authenticated;

-- ----------------------------------------------------------------------------
-- 4. jobs (public safe columns only; exact coords/geo_point hidden)
-- ----------------------------------------------------------------------------
GRANT SELECT (
  id, contractor_id, title, description, required_skills, salary, salary_unit,
  location, workers_required, start_date, duration, status,
  approx_latitude, approx_longitude, approx_geo_point, archived_at, created_at, updated_at
) ON TABLE public.jobs TO anon, authenticated;

GRANT INSERT (
  contractor_id, title, description, required_skills, salary, salary_unit,
  location, workers_required, start_date, duration, status,
  latitude, longitude, archived_at
) ON TABLE public.jobs TO authenticated;

GRANT UPDATE (
  title, description, required_skills, salary, salary_unit,
  location, workers_required, start_date, duration, status,
  latitude, longitude, archived_at
) ON TABLE public.jobs TO authenticated;

-- ----------------------------------------------------------------------------
-- 5. job_applications (no anon; RLS forces pending on insert; ids immutable)
-- ----------------------------------------------------------------------------
GRANT SELECT ON TABLE public.job_applications TO authenticated;
GRANT INSERT (job_id, worker_id, cover_note, status)
  ON TABLE public.job_applications TO authenticated;
GRANT UPDATE (cover_note, status)
  ON TABLE public.job_applications TO authenticated;

-- ----------------------------------------------------------------------------
-- 6. materials (public safe cols only; warehouse_address & exact coords hidden)
-- ----------------------------------------------------------------------------
GRANT SELECT (
  id, supplier_id, name, category, description, price, unit, quantity,
  location, image_url, approx_latitude, approx_longitude, approx_geo_point, archived_at,
  created_at, updated_at
) ON TABLE public.materials TO anon, authenticated;

GRANT INSERT (
  supplier_id, name, category, description, price, unit, quantity,
  location, warehouse_address, image_url, latitude, longitude, archived_at
) ON TABLE public.materials TO authenticated;

GRANT UPDATE (
  name, category, description, price, unit, quantity,
  location, warehouse_address, image_url, latitude, longitude, archived_at
) ON TABLE public.materials TO authenticated;

-- ----------------------------------------------------------------------------
-- 7. equipment (public safe cols only; yard_address & exact coords hidden)
-- ----------------------------------------------------------------------------
GRANT SELECT (
  id, owner_id, name, category, description, rental_price, price_unit,
  is_available, location, image_url, approx_latitude, approx_longitude, approx_geo_point,
  archived_at, created_at, updated_at
) ON TABLE public.equipment TO anon, authenticated;

GRANT INSERT (
  owner_id, name, category, description, rental_price, price_unit,
  is_available, location, yard_address, image_url, latitude, longitude,
  archived_at
) ON TABLE public.equipment TO authenticated;

GRANT UPDATE (
  name, category, description, rental_price, price_unit, is_available,
  location, yard_address, image_url, latitude, longitude, archived_at
) ON TABLE public.equipment TO authenticated;

-- ----------------------------------------------------------------------------
-- 8–10. orders, order_items, rentals (SELECT ONLY; all writes via RPCs!)
-- ----------------------------------------------------------------------------
GRANT SELECT ON TABLE public.orders TO authenticated;
GRANT SELECT ON TABLE public.order_items TO authenticated;
GRANT SELECT ON TABLE public.rentals TO authenticated;

-- ----------------------------------------------------------------------------
-- 11–12. conversations, conversation_members (SELECT ONLY; writes via RPCs!)
-- ----------------------------------------------------------------------------
GRANT SELECT ON TABLE public.conversations TO authenticated;
GRANT SELECT ON TABLE public.conversation_members TO authenticated;

-- ----------------------------------------------------------------------------
-- 13. messages (no anon; member-only RLS; identity cols immutable by trigger)
-- ----------------------------------------------------------------------------
GRANT SELECT ON TABLE public.messages TO authenticated;
GRANT INSERT (conversation_id, sender_id, body)
  ON TABLE public.messages TO authenticated;
GRANT UPDATE (body, edited_at, deleted_at)
  ON TABLE public.messages TO authenticated;

-- ----------------------------------------------------------------------------
-- 14. saved_addresses (strictly owner-only RLS; active acct required on writes)
-- ----------------------------------------------------------------------------
GRANT SELECT, DELETE ON TABLE public.saved_addresses TO authenticated;
GRANT INSERT (
  user_id, label, address_type, formatted_address, city,
  latitude, longitude, is_default
) ON TABLE public.saved_addresses TO authenticated;
GRANT UPDATE (
  label, address_type, formatted_address, city,
  latitude, longitude, is_default
) ON TABLE public.saved_addresses TO authenticated;

-- ----------------------------------------------------------------------------
-- 15. reports (no anon; insert forced open by RLS; update restricted to admin)
-- ----------------------------------------------------------------------------
GRANT SELECT ON TABLE public.reports TO authenticated;
GRANT INSERT (reporter_id, target_type, target_id, reason, status)
  ON TABLE public.reports TO authenticated;
GRANT UPDATE (status, reviewed_by, resolution_note, resolved_at)
  ON TABLE public.reports TO authenticated;

-- ----------------------------------------------------------------------------
-- 16. audit_logs (read-only for active super_admin via RLS; zero client writes)
-- ----------------------------------------------------------------------------
GRANT SELECT ON TABLE public.audit_logs TO authenticated;

-- ----------------------------------------------------------------------------
-- Public discovery RPC grants (explicit for locked-down default privileges)
-- ----------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.find_nearby_workers(double precision, double precision, double precision, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.find_nearby_workers(double precision, double precision, double precision, text) TO anon, authenticated;

REVOKE ALL ON FUNCTION public.find_nearby_jobs(double precision, double precision, double precision, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.find_nearby_jobs(double precision, double precision, double precision, text) TO anon, authenticated;

REVOKE ALL ON FUNCTION public.find_nearby_materials(double precision, double precision, double precision, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.find_nearby_materials(double precision, double precision, double precision, text) TO anon, authenticated;

REVOKE ALL ON FUNCTION public.find_nearby_equipment(double precision, double precision, double precision, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.find_nearby_equipment(double precision, double precision, double precision, text) TO anon, authenticated;
