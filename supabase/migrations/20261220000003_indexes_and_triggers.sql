-- ============================================================================
-- ShilpHub Phase 4 — Migration 003: Indexes & Triggers
-- ============================================================================

-- Foreign key & query indexes
CREATE INDEX idx_user_roles_user_id ON public.user_roles (user_id);
CREATE INDEX idx_user_roles_role ON public.user_roles (role);

CREATE INDEX idx_worker_profiles_available ON public.worker_profiles (is_available) WHERE archived_at IS NULL;
CREATE INDEX idx_worker_profiles_skills ON public.worker_profiles USING GIN (skills);
CREATE INDEX idx_worker_profiles_geo ON public.worker_profiles USING GIST (geo_point);

CREATE INDEX idx_jobs_contractor_id ON public.jobs (contractor_id);
CREATE INDEX idx_jobs_status ON public.jobs (status) WHERE archived_at IS NULL;
CREATE INDEX idx_jobs_skills ON public.jobs USING GIN (required_skills);
CREATE INDEX idx_jobs_geo ON public.jobs USING GIST (geo_point);

CREATE INDEX idx_job_applications_job_id ON public.job_applications (job_id);
CREATE INDEX idx_job_applications_worker_id ON public.job_applications (worker_id);

CREATE INDEX idx_materials_supplier_id ON public.materials (supplier_id);
CREATE INDEX idx_materials_category ON public.materials (category) WHERE archived_at IS NULL;
CREATE INDEX idx_materials_geo ON public.materials USING GIST (geo_point);

CREATE INDEX idx_equipment_owner_id ON public.equipment (owner_id);
CREATE INDEX idx_equipment_category ON public.equipment (category) WHERE archived_at IS NULL;
CREATE INDEX idx_equipment_available ON public.equipment (is_available) WHERE archived_at IS NULL;
CREATE INDEX idx_equipment_geo ON public.equipment USING GIST (geo_point);

CREATE INDEX idx_orders_buyer_id ON public.orders (buyer_id, created_at DESC);
CREATE INDEX idx_orders_supplier_id ON public.orders (supplier_id, created_at DESC);
CREATE INDEX idx_order_items_order_id ON public.order_items (order_id);

CREATE INDEX idx_rentals_equipment_id ON public.rentals (equipment_id);
CREATE INDEX idx_rentals_renter_id ON public.rentals (renter_id, created_at DESC);
CREATE INDEX idx_rentals_owner_id ON public.rentals (owner_id, created_at DESC);

CREATE INDEX idx_conversation_members_user_id ON public.conversation_members (user_id);
CREATE INDEX idx_messages_conversation_created ON public.messages (conversation_id, created_at ASC);

CREATE INDEX idx_profiles_geo ON public.profiles USING GIST (geo_point);

CREATE INDEX idx_saved_addresses_user_id ON public.saved_addresses (user_id);
CREATE INDEX idx_saved_addresses_geo ON public.saved_addresses USING GIST (geo_point);
CREATE UNIQUE INDEX idx_saved_addresses_one_default
  ON public.saved_addresses (user_id)
  WHERE is_default = true;

CREATE INDEX idx_reports_status ON public.reports (status, created_at DESC);
CREATE INDEX idx_audit_logs_actor_created ON public.audit_logs (actor_id, created_at DESC);
CREATE INDEX idx_audit_logs_target ON public.audit_logs (target_type, target_id);

-- updated_at triggers
CREATE TRIGGER trg_profiles_updated_at BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_worker_profiles_updated_at BEFORE UPDATE ON public.worker_profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_jobs_updated_at BEFORE UPDATE ON public.jobs
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_job_applications_updated_at BEFORE UPDATE ON public.job_applications
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_materials_updated_at BEFORE UPDATE ON public.materials
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_equipment_updated_at BEFORE UPDATE ON public.equipment
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_rentals_updated_at BEFORE UPDATE ON public.rentals
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_conversations_updated_at BEFORE UPDATE ON public.conversations
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_saved_addresses_updated_at BEFORE UPDATE ON public.saved_addresses
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
CREATE TRIGGER trg_reports_updated_at BEFORE UPDATE ON public.reports
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- PostGIS geo_point synchronization triggers
CREATE TRIGGER trg_profiles_geo BEFORE INSERT OR UPDATE OF latitude, longitude ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.sync_geo_point();
CREATE TRIGGER trg_worker_profiles_geo BEFORE INSERT OR UPDATE OF latitude, longitude ON public.worker_profiles
  FOR EACH ROW EXECUTE FUNCTION public.sync_geo_point();
CREATE TRIGGER trg_jobs_geo BEFORE INSERT OR UPDATE OF latitude, longitude ON public.jobs
  FOR EACH ROW EXECUTE FUNCTION public.sync_geo_point();
CREATE TRIGGER trg_materials_geo BEFORE INSERT OR UPDATE OF latitude, longitude ON public.materials
  FOR EACH ROW EXECUTE FUNCTION public.sync_geo_point();
CREATE TRIGGER trg_equipment_geo BEFORE INSERT OR UPDATE OF latitude, longitude ON public.equipment
  FOR EACH ROW EXECUTE FUNCTION public.sync_geo_point();
CREATE TRIGGER trg_saved_addresses_geo BEFORE INSERT OR UPDATE OF latitude, longitude ON public.saved_addresses
  FOR EACH ROW EXECUTE FUNCTION public.sync_geo_point();

-- Immutability guards
CREATE TRIGGER trg_orders_snapshot_immutable
  BEFORE UPDATE ON public.orders
  FOR EACH ROW EXECUTE FUNCTION public.prevent_location_snapshot_mutation();
CREATE TRIGGER trg_rentals_snapshot_immutable
  BEFORE UPDATE ON public.rentals
  FOR EACH ROW EXECUTE FUNCTION public.prevent_location_snapshot_mutation();
CREATE TRIGGER trg_audit_logs_immutable
  BEFORE UPDATE OR DELETE ON public.audit_logs
  FOR EACH ROW EXECUTE FUNCTION public.prevent_audit_log_mutation();

-- ----------------------------------------------------------------------------
-- Auth signup trigger: provision profile + public role ONLY (never super_admin)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_auth_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_requested_role text;
  v_safe_role text;
BEGIN
  v_requested_role := COALESCE(NEW.raw_user_meta_data ->> 'role', 'contractor');
  IF v_requested_role IN ('contractor', 'worker', 'supplier', 'equipment_owner') THEN
    v_safe_role := v_requested_role;
  ELSE
    -- Strictly refuse self-assignment of super_admin or unknown roles.
    v_safe_role := 'contractor';
  END IF;

  INSERT INTO public.profiles (id, full_name, email, phone_number, location)
  VALUES (
    NEW.id,
    COALESCE(NULLIF(trim(NEW.raw_user_meta_data ->> 'full_name'), ''), 'ShilpHub User'),
    NEW.email,
    COALESCE(NEW.raw_user_meta_data ->> 'phone_number', ''),
    COALESCE(NEW.raw_user_meta_data ->> 'location', '')
  )
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO public.user_roles (user_id, role)
  VALUES (NEW.id, v_safe_role)
  ON CONFLICT (user_id, role) DO NOTHING;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_auth_user();
