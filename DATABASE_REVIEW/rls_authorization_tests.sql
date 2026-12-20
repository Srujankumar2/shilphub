-- ============================================================================
-- ShilpHub — Strict RLS & Transaction Authorization Tests (STAGING ONLY!)
-- ============================================================================
-- Fixes S-18: NEVER uses broad WHEN OTHERS. Checks exact SQLSTATE values,
-- ROW_COUNT diagnostics, authorized success paths, and unauthorized rejections.
-- Wrapped in BEGIN ... ROLLBACK so zero fixture rows persist.
-- STATUS: NOT YET EXECUTED (no local PostgreSQL/Docker/Supabase CLI available).
-- ============================================================================

BEGIN;

-- Provision isolated synthetic test identities
INSERT INTO auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at, raw_user_meta_data
)
VALUES
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-0000000000a1', 'authenticated', 'authenticated', 'contractor@test.invalid', '', now(), '{"full_name":"Test Contractor","role":"contractor"}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-0000000000a2', 'authenticated', 'authenticated', 'supplier@test.invalid',   '', now(), '{"full_name":"Test Supplier","role":"supplier"}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-0000000000a3', 'authenticated', 'authenticated', 'rogue@test.invalid',      '', now(), '{"full_name":"Rogue Admin","role":"super_admin"}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-0000000000a4', 'authenticated', 'authenticated', 'suspended@test.invalid',  '', now(), '{"full_name":"Suspended Sup","role":"supplier"}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-0000000000a5', 'authenticated', 'authenticated', 'owner@test.invalid',      '', now(), '{"full_name":"Equip Owner","role":"equipment_owner"}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-0000000000a6', 'authenticated', 'authenticated', 'worker@test.invalid',     '', now(), '{"full_name":"Test Worker","role":"worker"}'),
  ('00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-0000000000a7', 'authenticated', 'authenticated', 'admin1@test.invalid',     '', now(), '{"full_name":"Admin One","role":"contractor"}');

-- Promote a7 as the ONLY active super_admin in this transaction
INSERT INTO public.user_roles (user_id, role, assigned_by)
VALUES ('00000000-0000-0000-0000-0000000000a7', 'super_admin', '00000000-0000-0000-0000-0000000000a7');

-- Suspend a4
SELECT set_config('shilphub.allow_admin_profile_mutation', 'true', true);
UPDATE public.profiles SET account_status = 'suspended' WHERE id = '00000000-0000-0000-0000-0000000000a4';
SELECT set_config('shilphub.allow_admin_profile_mutation', 'false', true);

-- Seed material & equipment fixtures
INSERT INTO public.materials (id, supplier_id, name, category, price, unit, quantity, location, warehouse_address, latitude, longitude)
VALUES ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a2', 'OPC 53 Cement', 'Cement & Concrete', 400.00, 'bag', 100.000, 'Pune', 'Secret Plot 9, MIDC Pune', 18.5314, 73.8446);

INSERT INTO public.equipment (id, owner_id, name, category, rental_price, price_unit, is_available, location, yard_address, latitude, longitude)
VALUES ('20000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-0000000000a5', 'Excavator 20T', 'Excavators', 10000.00, 'daily', true, 'Pune', 'Secret Yard 4, Hadapsar', 18.5018, 73.8636);

-- ----------------------------------------------------------------------------
-- TEST 1 (S-06): Rogue signup must NOT receive super_admin role
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = '00000000-0000-0000-0000-0000000000a3' AND role = 'super_admin') THEN
    RAISE EXCEPTION 'TEST_FAIL: Rogue signup received super_admin!';
  END IF;
  RAISE NOTICE 'PASS T1: super_admin self-assignment blocked on signup.';
END $$;

-- ----------------------------------------------------------------------------
-- TEST 2 (S-20 / S-13): anon marketplace SELECT works & hides exact columns
-- ----------------------------------------------------------------------------
SET LOCAL ROLE anon;
DO $$
DECLARE v_count integer;
BEGIN
  SELECT COUNT(*) INTO v_count FROM public.materials;
  IF v_count < 1 THEN RAISE EXCEPTION 'TEST_FAIL: anon could not read public materials!'; END IF;

  BEGIN
    PERFORM warehouse_address FROM public.materials LIMIT 1;
    RAISE EXCEPTION 'TEST_FAIL: anon read exact warehouse_address!';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS T2: anon browse works & warehouse_address is denied (SQLSTATE 42501).';
  END;
END $$;

-- ----------------------------------------------------------------------------
-- TEST 3 (S-01 / S-02): Direct client INSERT into orders rejected (42501)
-- ----------------------------------------------------------------------------
RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
DO $$
BEGIN
  BEGIN
    INSERT INTO public.orders (buyer_id, supplier_id, total_amount, delivery_location, origin_address, destination_address)
    VALUES ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', 0.01, 'X', 'O', 'D');
    RAISE EXCEPTION 'TEST_FAIL: Direct order insert succeeded!';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS T3: Direct order insert blocked (SQLSTATE 42501).';
  END;
END $$;

-- ----------------------------------------------------------------------------
-- TEST 4 (S-17 / S-21): Authorized order + idempotency + one-time stock restore
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_order1 uuid;
  v_order2 uuid;
  v_stock numeric;
BEGIN
  v_order1 := public.place_material_order(
    '10000000-0000-0000-0000-000000000001', 10.000, 'delivery',
    'Baner Site, Pune', 18.5590, 73.7868, 'idem-order-1'
  );
  -- Duplicate retry with same idempotency_key must return identical order id
  v_order2 := public.place_material_order(
    '10000000-0000-0000-0000-000000000001', 10.000, 'delivery',
    'Baner Site, Pune', 18.5590, 73.7868, 'idem-order-1'
  );
  IF v_order1 <> v_order2 THEN
    RAISE EXCEPTION 'TEST_FAIL: Idempotency key returned different order IDs!';
  END IF;

  SELECT quantity INTO v_stock FROM public.materials WHERE id = '10000000-0000-0000-0000-000000000001';
  IF v_stock <> 90.000 THEN
    RAISE EXCEPTION 'TEST_FAIL: Expected stock 90.000, got %', v_stock;
  END IF;

  -- Cancel restores stock once
  PERFORM public.update_order_status(v_order1, 'cancelled');
  SELECT quantity INTO v_stock FROM public.materials WHERE id = '10000000-0000-0000-0000-000000000001';
  IF v_stock <> 100.000 THEN
    RAISE EXCEPTION 'TEST_FAIL: Expected restored stock 100.000, got %', v_stock;
  END IF;

  -- Second cancel MUST fail (terminal state -> P0001)
  BEGIN
    PERFORM public.update_order_status(v_order1, 'cancelled');
    RAISE EXCEPTION 'TEST_FAIL: Double cancellation succeeded!';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE '%terminal status%' THEN RAISE; END IF;
  END;

  RAISE NOTICE 'PASS T4: Order idempotency & one-time stock restoration verified.';
END $$;

-- ----------------------------------------------------------------------------
-- TEST 5 (S-15 / S-16): Server-side CEIL rental duration & conflict detection
-- ----------------------------------------------------------------------------
DO $$
DECLARE
  v_r1 uuid;
  v_r2 uuid;
  v_units integer;
  v_est numeric;
BEGIN
  -- 25 hours on a daily unit => CEIL(25/24) = 2 billable days = 20000.00
  v_r1 := public.request_equipment_rental(
    '20000000-0000-0000-0000-000000000001',
    '2027-01-10 08:00+00'::timestamptz,
    '2027-01-11 09:00+00'::timestamptz,
    'delivery', 'Baner Site', 18.5590, 73.7868, 'idem-rent-1'
  );
  SELECT duration_units, estimated_amount INTO v_units, v_est FROM public.rentals WHERE id = v_r1;
  IF v_units <> 2 OR v_est <> 20000.00 THEN
    RAISE EXCEPTION 'TEST_FAIL: Expected 2 days / 20000.00, got % / %', v_units, v_est;
  END IF;

  -- Second overlapping request created
  v_r2 := public.request_equipment_rental(
    '20000000-0000-0000-0000-000000000001',
    '2027-01-11 00:00+00'::timestamptz,
    '2027-01-12 00:00+00'::timestamptz,
    'pickup', 'Baner Site', 18.5590, 73.7868, 'idem-rent-2'
  );

  -- Switch to owner a5: approve r1 (ok), then approving overlapping r2 must fail!
  PERFORM set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a5', true);
  PERFORM public.update_rental_status(v_r1, 'approved');
  BEGIN
    PERFORM public.update_rental_status(v_r2, 'approved');
    RAISE EXCEPTION 'TEST_FAIL: Overlapping rental approval succeeded!';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE 'Booking conflict:%' THEN RAISE; END IF;
  END;

  RAISE NOTICE 'PASS T5: Server CEIL rental pricing & GiST overlap rejection verified.';
END $$;

-- ----------------------------------------------------------------------------
-- TEST 6 (S-12): Direct conversation idempotency & no self-add bypass
-- ----------------------------------------------------------------------------
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
DO $$
DECLARE
  v_c1 uuid;
  v_c2 uuid;
BEGIN
  v_c1 := public.get_or_create_direct_conversation('00000000-0000-0000-0000-0000000000a2', 'Cement');
  v_c2 := public.get_or_create_direct_conversation('00000000-0000-0000-0000-0000000000a2', 'Cement');
  IF v_c1 <> v_c2 THEN
    RAISE EXCEPTION 'TEST_FAIL: Duplicate direct conversation created!';
  END IF;

  -- Unauthorized self-join into conversation_members must fail with 42501
  BEGIN
    INSERT INTO public.conversation_members (conversation_id, user_id)
    VALUES (v_c1, '00000000-0000-0000-0000-0000000000a5');
    RAISE EXCEPTION 'TEST_FAIL: Direct conversation_members insert succeeded!';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS T6: Direct DM deduplicated & self-join blocked (SQLSTATE 42501).';
  END;
END $$;

-- ----------------------------------------------------------------------------
-- TEST 7 (S-18 / S-19): Ordinary user CANNOT write audit_logs (exact SQLSTATE!)
-- ----------------------------------------------------------------------------
DO $$
BEGIN
  BEGIN
    PERFORM public.log_admin_event('fake', 'test', '1', 'Attempt');
    RAISE EXCEPTION 'TEST_FAIL: Ordinary user executed log_admin_event!';
  EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'PASS T7: log_admin_event explicitly revoked (SQLSTATE 42501).';
  END;
END $$;

-- ----------------------------------------------------------------------------
-- TEST 8 (S-14 / S-19): Last active Super Admin cannot be suspended/revoked
-- ----------------------------------------------------------------------------
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a7', true);
DO $$
BEGIN
  BEGIN
    PERFORM public.admin_set_account_status('00000000-0000-0000-0000-0000000000a7', 'suspended', 'Self suspend');
    RAISE EXCEPTION 'TEST_FAIL: Last active Super Admin suspended themselves!';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE 'Cannot suspend the last active Super Admin%' THEN RAISE; END IF;
  END;

  BEGIN
    PERFORM public.admin_revoke_role('00000000-0000-0000-0000-0000000000a7', 'super_admin');
    RAISE EXCEPTION 'TEST_FAIL: Last active Super Admin revoked themselves!';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE 'Cannot remove the last active Super Admin%' THEN RAISE; END IF;
  END;

  RAISE NOTICE 'PASS T8: Last active Super Admin protection verified.';
END $$;

-- ----------------------------------------------------------------------------
-- TEST 9 (S-14): Suspended user CANNOT update profile or place orders
-- ----------------------------------------------------------------------------
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a4', true);
DO $$
DECLARE v_rows integer;
BEGIN
  UPDATE public.profiles SET location = 'Hacked' WHERE id = '00000000-0000-0000-0000-0000000000a4';
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'TEST_FAIL: Suspended user updated own profile (rows=%)!', v_rows;
  END IF;

  BEGIN
    PERFORM public.place_material_order('10000000-0000-0000-0000-000000000001', 1, 'pickup', 'Test');
    RAISE EXCEPTION 'TEST_FAIL: Suspended user placed an order!';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE '%Active authenticated account required%' THEN RAISE; END IF;
  END;

  RAISE NOTICE 'PASS T9: Suspended account blocked from profile update & orders.';
END $$;

ROLLBACK;
