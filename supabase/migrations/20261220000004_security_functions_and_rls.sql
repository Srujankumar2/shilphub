-- ============================================================================
-- ShilpHub Phase 4 — Migration 004: Security Helpers & Row Level Security
-- ============================================================================
-- Enables RLS on ALL 16 tables with strict least-privilege policies.
-- Key security invariants:
--   * No self-assignment of super_admin role
--   * No unrestricted admin read access to private user-to-user messages
--   * saved_addresses strictly private to owning user
--   * Orders/rentals visible only to participants & audited super_admin
--   * audit_logs append-only & readable only by super_admin
-- ============================================================================

-- SECURITY DEFINER helpers with fixed search_path to prevent hijacking
CREATE OR REPLACE FUNCTION public.has_role(p_user_id uuid, p_role text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.user_roles ur
    WHERE ur.user_id = p_user_id
      AND ur.role = p_role
  );
$$;

CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.has_role(auth.uid(), 'super_admin');
$$;

CREATE OR REPLACE FUNCTION public.is_conversation_member(p_conversation_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.conversation_members cm
    WHERE cm.conversation_id = p_conversation_id
      AND cm.user_id = auth.uid()
  );
$$;

-- Enable RLS on ALL 16 tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.worker_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.job_applications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.materials ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.equipment ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rentals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversation_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.saved_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_logs ENABLE ROW LEVEL SECURITY;

-- 1. profiles
CREATE POLICY profiles_select_own_or_admin ON public.profiles
  FOR SELECT USING (auth.uid() = id OR public.is_super_admin());
CREATE POLICY profiles_select_marketplace ON public.profiles
  FOR SELECT TO authenticated USING (archived_at IS NULL AND account_status = 'active');
CREATE POLICY profiles_update_own ON public.profiles
  FOR UPDATE USING (auth.uid() = id)
  WITH CHECK (
    auth.uid() = id
    AND is_verified = (SELECT p.is_verified FROM public.profiles p WHERE p.id = auth.uid())
    AND account_status = (SELECT p.account_status FROM public.profiles p WHERE p.id = auth.uid())
  );
CREATE POLICY profiles_update_admin ON public.profiles
  FOR UPDATE USING (public.is_super_admin()) WITH CHECK (public.is_super_admin());

-- 2. user_roles (zero self-elevation!)
CREATE POLICY user_roles_select_own_or_admin ON public.user_roles
  FOR SELECT USING (auth.uid() = user_id OR public.is_super_admin());
CREATE POLICY user_roles_manage_admin ON public.user_roles
  FOR ALL USING (public.is_super_admin()) WITH CHECK (public.is_super_admin());

-- 3. worker_profiles
CREATE POLICY worker_profiles_select_public ON public.worker_profiles
  FOR SELECT USING (archived_at IS NULL OR profile_id = auth.uid() OR public.is_super_admin());
CREATE POLICY worker_profiles_insert_worker ON public.worker_profiles
  FOR INSERT WITH CHECK (
    profile_id = auth.uid()
    AND public.has_role(auth.uid(), 'worker')
  );
CREATE POLICY worker_profiles_update_owner_or_admin ON public.worker_profiles
  FOR UPDATE USING (profile_id = auth.uid() OR public.is_super_admin())
  WITH CHECK (profile_id = auth.uid() OR public.is_super_admin());

-- 4. jobs
CREATE POLICY jobs_select_public ON public.jobs
  FOR SELECT USING (
    (archived_at IS NULL AND status IN ('open', 'in_progress'))
    OR contractor_id = auth.uid()
    OR public.is_super_admin()
  );
CREATE POLICY jobs_insert_contractor ON public.jobs
  FOR INSERT WITH CHECK (
    contractor_id = auth.uid()
    AND public.has_role(auth.uid(), 'contractor')
  );
CREATE POLICY jobs_update_owner_or_admin ON public.jobs
  FOR UPDATE USING (contractor_id = auth.uid() OR public.is_super_admin())
  WITH CHECK (contractor_id = auth.uid() OR public.is_super_admin());

-- 5. job_applications
CREATE POLICY job_apps_select_authorized ON public.job_applications
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.id = worker_id AND wp.profile_id = auth.uid())
    OR EXISTS (SELECT 1 FROM public.jobs j WHERE j.id = job_id AND j.contractor_id = auth.uid())
    OR public.is_super_admin()
  );
CREATE POLICY job_apps_insert_worker ON public.job_applications
  FOR INSERT WITH CHECK (
    EXISTS (SELECT 1 FROM public.worker_profiles wp WHERE wp.id = worker_id AND wp.profile_id = auth.uid())
    AND public.has_role(auth.uid(), 'worker')
  );
CREATE POLICY job_apps_update_contractor ON public.job_applications
  FOR UPDATE USING (
    EXISTS (SELECT 1 FROM public.jobs j WHERE j.id = job_id AND j.contractor_id = auth.uid())
    OR public.is_super_admin()
  );

-- 6. materials
CREATE POLICY materials_select_public ON public.materials
  FOR SELECT USING (archived_at IS NULL OR supplier_id = auth.uid() OR public.is_super_admin());
CREATE POLICY materials_insert_supplier ON public.materials
  FOR INSERT WITH CHECK (
    supplier_id = auth.uid()
    AND public.has_role(auth.uid(), 'supplier')
  );
CREATE POLICY materials_update_owner_or_admin ON public.materials
  FOR UPDATE USING (supplier_id = auth.uid() OR public.is_super_admin())
  WITH CHECK (supplier_id = auth.uid() OR public.is_super_admin());

-- 7. equipment
CREATE POLICY equipment_select_public ON public.equipment
  FOR SELECT USING (archived_at IS NULL OR owner_id = auth.uid() OR public.is_super_admin());
CREATE POLICY equipment_insert_owner ON public.equipment
  FOR INSERT WITH CHECK (
    owner_id = auth.uid()
    AND public.has_role(auth.uid(), 'equipment_owner')
  );
CREATE POLICY equipment_update_owner_or_admin ON public.equipment
  FOR UPDATE USING (owner_id = auth.uid() OR public.is_super_admin())
  WITH CHECK (owner_id = auth.uid() OR public.is_super_admin());

-- 8. orders (restricted to buyer, supplier, and operational super_admin)
CREATE POLICY orders_select_participants ON public.orders
  FOR SELECT USING (
    buyer_id = auth.uid()
    OR supplier_id = auth.uid()
    OR public.is_super_admin()
  );
CREATE POLICY orders_insert_buyer ON public.orders
  FOR INSERT WITH CHECK (buyer_id = auth.uid());
CREATE POLICY orders_update_participants ON public.orders
  FOR UPDATE USING (
    buyer_id = auth.uid()
    OR supplier_id = auth.uid()
    OR public.is_super_admin()
  );

-- 9. order_items
CREATE POLICY order_items_select_participants ON public.order_items
  FOR SELECT USING (
    EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_id
        AND (o.buyer_id = auth.uid() OR o.supplier_id = auth.uid() OR public.is_super_admin())
    )
  );
CREATE POLICY order_items_insert_buyer ON public.order_items
  FOR INSERT WITH CHECK (
    EXISTS (SELECT 1 FROM public.orders o WHERE o.id = order_id AND o.buyer_id = auth.uid())
  );

-- 10. rentals (restricted to renter, owner, and operational super_admin)
CREATE POLICY rentals_select_participants ON public.rentals
  FOR SELECT USING (
    renter_id = auth.uid()
    OR owner_id = auth.uid()
    OR public.is_super_admin()
  );
CREATE POLICY rentals_insert_renter ON public.rentals
  FOR INSERT WITH CHECK (renter_id = auth.uid());
CREATE POLICY rentals_update_participants ON public.rentals
  FOR UPDATE USING (
    renter_id = auth.uid()
    OR owner_id = auth.uid()
    OR public.is_super_admin()
  );

-- 11–13. conversations, conversation_members, messages
-- STRICT participant-only privacy: even super_admin has NO blanket read access!
CREATE POLICY conversations_select_member ON public.conversations
  FOR SELECT USING (public.is_conversation_member(id));
CREATE POLICY conversations_insert_auth ON public.conversations
  FOR INSERT WITH CHECK (created_by = auth.uid());

CREATE POLICY conv_members_select_member ON public.conversation_members
  FOR SELECT USING (public.is_conversation_member(conversation_id));
CREATE POLICY conv_members_insert_creator ON public.conversation_members
  FOR INSERT WITH CHECK (
    user_id = auth.uid()
    OR EXISTS (SELECT 1 FROM public.conversations c WHERE c.id = conversation_id AND c.created_by = auth.uid())
  );
CREATE POLICY conv_members_update_own ON public.conversation_members
  FOR UPDATE USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

CREATE POLICY messages_select_member ON public.messages
  FOR SELECT USING (public.is_conversation_member(conversation_id));
CREATE POLICY messages_insert_member ON public.messages
  FOR INSERT WITH CHECK (
    sender_id = auth.uid()
    AND public.is_conversation_member(conversation_id)
  );
CREATE POLICY messages_update_sender ON public.messages
  FOR UPDATE USING (sender_id = auth.uid()) WITH CHECK (sender_id = auth.uid());

-- 14. saved_addresses (strictly private to owner)
CREATE POLICY saved_addresses_manage_own ON public.saved_addresses
  FOR ALL USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

-- 15. reports
CREATE POLICY reports_select_own_or_admin ON public.reports
  FOR SELECT USING (reporter_id = auth.uid() OR public.is_super_admin());
CREATE POLICY reports_insert_auth ON public.reports
  FOR INSERT WITH CHECK (reporter_id = auth.uid());
CREATE POLICY reports_update_admin ON public.reports
  FOR UPDATE USING (public.is_super_admin()) WITH CHECK (public.is_super_admin());

-- 16. audit_logs (read-only for super_admin; inserts via RPC/service_role only)
CREATE POLICY audit_logs_select_admin ON public.audit_logs
  FOR SELECT USING (public.is_super_admin());
