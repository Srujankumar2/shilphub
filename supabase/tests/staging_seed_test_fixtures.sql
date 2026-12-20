-- ============================================================================
-- ShilpHub — Staging Test Fixture Seeder (STAGING ONLY!)
-- ============================================================================
-- NEVER run against the production database (nrjjzfsuajsxcfmxddor).
--
-- Prerequisites:
--   In shilphub-staging Dashboard -> Authentication -> Users -> Add user
--   Create 4 dedicated staging users (check "Auto Confirm User"):
--     1. contractor.staging@example.com
--     2. supplier.staging@example.com
--     3. owner.staging@example.com
--     4. suspended.staging@example.com
--   (Or edit the 4 email variables below to match yours.)
--
-- Output: returns material_id and equipment_id to paste into
--   config/staging_test_accounts.json
-- ============================================================================

DO $$
DECLARE
  v_contractor_email text := 'contractor.staging@example.com';
  v_supplier_email   text := 'supplier.staging@example.com';
  v_owner_email      text := 'owner.staging@example.com';
  v_suspended_email  text := 'suspended.staging@example.com';

  v_contractor_id uuid;
  v_supplier_id   uuid;
  v_owner_id      uuid;
  v_suspended_id  uuid;
BEGIN
  SELECT id INTO v_contractor_id FROM auth.users WHERE email = v_contractor_email;
  SELECT id INTO v_supplier_id   FROM auth.users WHERE email = v_supplier_email;
  SELECT id INTO v_owner_id      FROM auth.users WHERE email = v_owner_email;
  SELECT id INTO v_suspended_id  FROM auth.users WHERE email = v_suspended_email;

  IF v_contractor_id IS NULL OR v_supplier_id IS NULL OR v_owner_id IS NULL OR v_suspended_id IS NULL THEN
    RAISE EXCEPTION 'Create all 4 staging Auth users first (missing at least one of: %, %, %, %).',
      v_contractor_email, v_supplier_email, v_owner_email, v_suspended_email;
  END IF;

  -- Ensure expected roles (never grants super_admin)
  INSERT INTO public.user_roles (user_id, role)
  VALUES
    (v_contractor_id, 'contractor'),
    (v_supplier_id,   'supplier'),
    (v_owner_id,      'equipment_owner'),
    (v_suspended_id,  'contractor')
  ON CONFLICT (user_id, role) DO NOTHING;

  -- Ensure active status for contractor/supplier/owner, suspended for test #4
  PERFORM set_config('shilphub.allow_admin_profile_mutation', 'true', true);
  UPDATE public.profiles SET account_status = 'active'
  WHERE id IN (v_contractor_id, v_supplier_id, v_owner_id);
  UPDATE public.profiles SET account_status = 'suspended'
  WHERE id = v_suspended_id;
  PERFORM set_config('shilphub.allow_admin_profile_mutation', 'false', true);

  -- Deterministic staging material fixture (stock reset to 10.000 on re-run)
  INSERT INTO public.materials (
    id, supplier_id, name, category, description, price, unit, quantity,
    location, warehouse_address, latitude, longitude, archived_at
  ) VALUES (
    '90000000-0000-0000-0000-000000000001',
    v_supplier_id,
    'Staging Test Cement OPC 53',
    'Cement & Concrete',
    'Disposable staging concurrency test fixture',
    400.00,
    'bag',
    10.000,
    'Pune',
    'CONFIDENTIAL Staging Plot 9, MIDC Pune',
    18.5314,
    73.8446,
    NULL
  )
  ON CONFLICT (id) DO UPDATE SET
    supplier_id = EXCLUDED.supplier_id,
    quantity = 10.000,
    archived_at = NULL;

  -- Deterministic staging equipment fixture (daily @ 10000.00)
  INSERT INTO public.equipment (
    id, owner_id, name, category, description, rental_price, price_unit,
    is_available, location, yard_address, latitude, longitude, archived_at
  ) VALUES (
    '90000000-0000-0000-0000-000000000002',
    v_owner_id,
    'Staging Test Excavator 20T',
    'Excavators',
    'Disposable staging overlap test fixture',
    10000.00,
    'daily',
    true,
    'Pune',
    'CONFIDENTIAL Staging Yard 4, Hadapsar Pune',
    18.5018,
    73.8636,
    NULL
  )
  ON CONFLICT (id) DO UPDATE SET
    owner_id = EXCLUDED.owner_id,
    is_available = true,
    archived_at = NULL;

  -- Deterministic private saved address owned by supplier (for cross-user isolation check)
  INSERT INTO public.saved_addresses (
    id, user_id, label, address_type, formatted_address, city, latitude, longitude, is_default
  ) VALUES (
    '90000000-0000-0000-0000-000000000003',
    v_supplier_id,
    'Supplier Private Godown',
    'delivery',
    'CONFIDENTIAL Lane 7, Bhosari Pune',
    'Pune',
    18.6298,
    73.8475,
    true
  )
  ON CONFLICT (id) DO UPDATE SET
    user_id = EXCLUDED.user_id;
END $$;

SELECT
  '90000000-0000-0000-0000-000000000001' AS material_id,
  '90000000-0000-0000-0000-000000000002' AS equipment_id,
  '90000000-0000-0000-0000-000000000003' AS supplier_saved_address_id;
