-- ============================================================================
-- ShilpHub — Visible Result-Table Authorization Tests T1–T9 (STAGING ONLY!)
-- ============================================================================
-- Based on final migrations 001–008.
-- Runs inside BEGIN ... ROLLBACK so ZERO test fixtures persist.
-- Returns a single visible table with:
--   test_id | test_description | expected_result | actual_result | status | error_details
--
-- NEVER run against the production database (nrjjzfsuajsxcfmxddor).
-- ============================================================================

BEGIN;

CREATE TEMP TABLE _test_results (
  test_id text PRIMARY KEY,
  test_description text NOT NULL,
  expected_result text NOT NULL,
  actual_result text NOT NULL,
  status text NOT NULL CHECK (status IN ('PASS', 'FAIL')),
  error_details text
) ON COMMIT DROP;

-- Provision synthetic test identities (rolled back cleanly at end)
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

-- Promote a7 as the sole active super_admin in this transaction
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
-- T1 (S-06): Rogue signup requesting super_admin must be downgraded
-- ----------------------------------------------------------------------------
DO $$
DECLARE v_roles text;
BEGIN
  SELECT string_agg(role, ',') INTO v_roles
  FROM public.user_roles
  WHERE user_id = '00000000-0000-0000-0000-0000000000a3';

  INSERT INTO _test_results VALUES (
    'T1',
    'Block super_admin self-assignment on signup (S-06)',
    'Role downgraded to contractor (no super_admin)',
    'Assigned role(s): ' || COALESCE(v_roles, 'none'),
    CASE WHEN COALESCE(v_roles, '') = 'contractor' THEN 'PASS' ELSE 'FAIL' END,
    CASE WHEN COALESCE(v_roles, '') = 'contractor' THEN NULL ELSE 'Unexpected role assigned: ' || COALESCE(v_roles, 'none') END
  );
END $$;

-- ----------------------------------------------------------------------------
-- T2 (S-13 / S-20): anon browse works & exact warehouse_address denied (42501)
-- ----------------------------------------------------------------------------
SET LOCAL ROLE anon;
DO $$
DECLARE v_count integer := 0; v_denied boolean := false; v_err text := NULL;
BEGIN
  SELECT COUNT(*) INTO v_count FROM public.materials;
  BEGIN
    PERFORM warehouse_address FROM public.materials LIMIT 1;
    v_err := 'Exact warehouse_address SELECT unexpectedly succeeded';
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := true;
  END;
  RESET ROLE;
  INSERT INTO _test_results VALUES (
    'T2',
    'anon safe browse & private column denial (S-13/S-20)',
    'visible_rows>=1 AND warehouse_address raises 42501',
    'visible_rows=' || v_count || ', denied_42501=' || v_denied,
    CASE WHEN v_count >= 1 AND v_denied THEN 'PASS' ELSE 'FAIL' END,
    v_err
  );
END $$;

-- ----------------------------------------------------------------------------
-- T3 (S-01 / S-02): Direct client INSERT into orders rejected (42501)
-- ----------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
DO $$
DECLARE v_denied boolean := false; v_err text := NULL;
BEGIN
  BEGIN
    INSERT INTO public.orders (buyer_id, supplier_id, total_amount, delivery_location, origin_address, destination_address)
    VALUES ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', 0.01, 'X', 'O', 'D');
    v_err := 'Direct order INSERT succeeded (price manipulation bypass!)';
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := true;
  END;
  RESET ROLE;
  INSERT INTO _test_results VALUES (
    'T3',
    'Block direct client INSERT into orders (S-01/S-02)',
    'Raises SQLSTATE 42501 insufficient_privilege',
    'denied_42501=' || v_denied,
    CASE WHEN v_denied THEN 'PASS' ELSE 'FAIL' END,
    v_err
  );
END $$;

-- ----------------------------------------------------------------------------
-- T4 (S-17 / S-21): Order idempotency, stock deduction & one-time restore
-- ----------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
DO $$
DECLARE
  v_o1 uuid; v_o2 uuid; v_after numeric; v_restored numeric;
  v_dbl_blocked boolean := false; v_err text := NULL;
BEGIN
  v_o1 := public.place_material_order('10000000-0000-0000-0000-000000000001', 10.000, 'delivery', 'Baner Site', 18.5590, 73.7868, 'idem-order-1');
  v_o2 := public.place_material_order('10000000-0000-0000-0000-000000000001', 10.000, 'delivery', 'Baner Site', 18.5590, 73.7868, 'idem-order-1');
  SELECT quantity INTO v_after FROM public.materials WHERE id = '10000000-0000-0000-0000-000000000001';
  PERFORM public.update_order_status(v_o1, 'cancelled');
  SELECT quantity INTO v_restored FROM public.materials WHERE id = '10000000-0000-0000-0000-000000000001';
  BEGIN
    PERFORM public.update_order_status(v_o1, 'cancelled');
    v_err := 'Second cancel unexpectedly succeeded';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM LIKE '%terminal status%' THEN v_dbl_blocked := true;
    ELSE v_err := SQLSTATE || ': ' || SQLERRM;
    END IF;
  END;
  RESET ROLE;
  INSERT INTO _test_results VALUES (
    'T4',
    'Order idempotency, stock deduct & 1-time restore (S-17/S-21)',
    'same_id=true, after=90, restored=100, dbl_cancel_blocked=true',
    'same_id=' || (v_o1 = v_o2) || ', after=' || v_after || ', restored=' || v_restored || ', dbl_cancel_blocked=' || v_dbl_blocked,
    CASE WHEN v_o1 = v_o2 AND v_after = 90.000 AND v_restored = 100.000 AND v_dbl_blocked THEN 'PASS' ELSE 'FAIL' END,
    v_err
  );
END $$;

-- ----------------------------------------------------------------------------
-- T5 (S-15 / S-16): Server CEIL rental pricing & GiST overlap conflict
-- ----------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
DO $$
DECLARE
  v_r1 uuid; v_r2 uuid; v_units integer; v_est numeric;
  v_conflict boolean := false; v_err text := NULL;
BEGIN
  v_r1 := public.request_equipment_rental('20000000-0000-0000-0000-000000000001', '2027-01-10 08:00+00', '2027-01-11 09:00+00', 'delivery', 'Baner', 18.5590, 73.7868, 'idem-r1');
  SELECT duration_units, estimated_amount INTO v_units, v_est FROM public.rentals WHERE id = v_r1;
  v_r2 := public.request_equipment_rental('20000000-0000-0000-0000-000000000001', '2027-01-11 00:00+00', '2027-01-12 00:00+00', 'pickup', 'Baner', 18.5590, 73.7868, 'idem-r2');

  PERFORM set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a5', true);
  PERFORM public.update_rental_status(v_r1, 'approved');
  BEGIN
    PERFORM public.update_rental_status(v_r2, 'approved');
    v_err := 'Overlapping rental approval unexpectedly succeeded';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM LIKE 'Booking conflict:%' THEN v_conflict := true;
    ELSE v_err := SQLSTATE || ': ' || SQLERRM;
    END IF;
  END;
  RESET ROLE;
  INSERT INTO _test_results VALUES (
    'T5',
    'Server CEIL rental pricing & GiST overlap block (S-15/S-16)',
    '25h daily -> units=2, est=20000, overlap_blocked=true',
    'units=' || v_units || ', est=' || v_est || ', overlap_blocked=' || v_conflict,
    CASE WHEN v_units = 2 AND v_est = 20000.00 AND v_conflict THEN 'PASS' ELSE 'FAIL' END,
    v_err
  );
END $$;

-- ----------------------------------------------------------------------------
-- T6 (S-12): Direct DM deduplication & self-join rejection (42501)
-- ----------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
DO $$
DECLARE v_c1 uuid; v_c2 uuid; v_blocked boolean := false; v_err text := NULL;
BEGIN
  v_c1 := public.get_or_create_direct_conversation('00000000-0000-0000-0000-0000000000a2', 'Cement');
  v_c2 := public.get_or_create_direct_conversation('00000000-0000-0000-0000-0000000000a2', 'Cement');
  BEGIN
    INSERT INTO public.conversation_members (conversation_id, user_id)
    VALUES (v_c1, '00000000-0000-0000-0000-0000000000a5');
    v_err := 'Unauthorized conversation_members INSERT succeeded';
  EXCEPTION WHEN insufficient_privilege THEN v_blocked := true;
  END;
  RESET ROLE;
  INSERT INTO _test_results VALUES (
    'T6',
    'Direct DM deduplication & no self-join (S-12)',
    'same_conv=true AND self_join raises 42501',
    'same_conv=' || (v_c1 = v_c2) || ', self_join_42501=' || v_blocked,
    CASE WHEN v_c1 = v_c2 AND v_blocked THEN 'PASS' ELSE 'FAIL' END,
    v_err
  );
END $$;

-- ----------------------------------------------------------------------------
-- T7 (S-19): Ordinary user cannot call log_admin_event (42501)
-- ----------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a1', true);
DO $$
DECLARE v_blocked boolean := false; v_err text := NULL;
BEGIN
  BEGIN
    PERFORM public.log_admin_event('fake', 'test', '1', 'Attempt');
    v_err := 'Ordinary user executed log_admin_event!';
  EXCEPTION WHEN insufficient_privilege THEN v_blocked := true;
  END;
  RESET ROLE;
  INSERT INTO _test_results VALUES (
    'T7',
    'Block client-generated audit log forgery (S-19)',
    'Raises SQLSTATE 42501 insufficient_privilege',
    'blocked_42501=' || v_blocked,
    CASE WHEN v_blocked THEN 'PASS' ELSE 'FAIL' END,
    v_err
  );
END $$;

-- ----------------------------------------------------------------------------
-- T8 (S-19): Last active Super Admin cannot be suspended or revoked
-- ----------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a7', true);
DO $$
DECLARE v_susp_blocked boolean := false; v_rev_blocked boolean := false; v_err text := NULL;
BEGIN
  BEGIN
    PERFORM public.admin_set_account_status('00000000-0000-0000-0000-0000000000a7', 'suspended', 'Self');
    v_err := 'Last active admin self-suspend succeeded!';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM LIKE 'Cannot suspend the last active Super Admin%' THEN v_susp_blocked := true;
    ELSE v_err := SQLSTATE || ': ' || SQLERRM;
    END IF;
  END;
  BEGIN
    PERFORM public.admin_revoke_role('00000000-0000-0000-0000-0000000000a7', 'super_admin');
    v_err := COALESCE(v_err || '; ', '') || 'Last active admin self-revoke succeeded!';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM LIKE 'Cannot remove the last active Super Admin%' THEN v_rev_blocked := true;
    ELSE v_err := COALESCE(v_err || '; ', '') || SQLSTATE || ': ' || SQLERRM;
    END IF;
  END;
  RESET ROLE;
  INSERT INTO _test_results VALUES (
    'T8',
    'Protect last active Super Admin (S-19)',
    'suspend_blocked=true AND revoke_blocked=true',
    'suspend_blocked=' || v_susp_blocked || ', revoke_blocked=' || v_rev_blocked,
    CASE WHEN v_susp_blocked AND v_rev_blocked THEN 'PASS' ELSE 'FAIL' END,
    v_err
  );
END $$;

-- ----------------------------------------------------------------------------
-- T9 (S-14): Suspended account blocked from profile edits & orders
-- ----------------------------------------------------------------------------
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000a4', true);
DO $$
DECLARE v_rows integer := 0; v_ord_blocked boolean := false; v_err text := NULL;
BEGIN
  UPDATE public.profiles SET location = 'Hacked' WHERE id = '00000000-0000-0000-0000-0000000000a4';
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 0 THEN v_err := 'Suspended user updated ' || v_rows || ' profile row(s)'; END IF;
  BEGIN
    PERFORM public.place_material_order('10000000-0000-0000-0000-000000000001', 1, 'pickup', 'Test');
    v_err := COALESCE(v_err || '; ', '') || 'Suspended user placed an order!';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM LIKE '%Active authenticated account required%' THEN v_ord_blocked := true;
    ELSE v_err := COALESCE(v_err || '; ', '') || SQLSTATE || ': ' || SQLERRM;
    END IF;
  END;
  RESET ROLE;
  INSERT INTO _test_results VALUES (
    'T9',
    'Enforce account suspension on writes (S-14)',
    'profile_rows_updated=0 AND order_blocked=true',
    'profile_rows_updated=' || v_rows || ', order_blocked=' || v_ord_blocked,
    CASE WHEN v_rows = 0 AND v_ord_blocked THEN 'PASS' ELSE 'FAIL' END,
    v_err
  );
END $$;

-- Visible result table (rolled back cleanly right after!)
SELECT test_id, test_description, expected_result, actual_result, status, error_details
FROM _test_results
ORDER BY test_id;

ROLLBACK;
