# ShilpHub — Staging Database Validation Guide (Phase 5)

> **CRITICAL:** Do **NOT** run any of these steps against your production Supabase project (`nrjjzfsuajsxcfmxddor`). Run them **only** in a disposable staging project (e.g. `shilphub-staging`).

---

## Step 1 — Create Disposable Staging Project

1. Open [Supabase Dashboard](https://supabase.com/dashboard) → **New project**.
2. Name: `shilphub-staging` (Free tier is sufficient).
3. Choose the same region as your main project, set a temporary password, and wait ~60–90 seconds for provisioning.
4. Keep your existing ShilpHub project (`nrjjzfsuajsxcfmxddor`) untouched.

---

## Step 2 — Run Migrations 001 → 007 in Staging SQL Editor

Open **staging → SQL Editor → New query** and execute each file **verbatim, in strict order**, confirming `Success` after each:

1. `supabase/migrations/20261220000001_extensions_and_types.sql`
2. `supabase/migrations/20261220000002_core_tables.sql`
3. `supabase/migrations/20261220000003_indexes_and_triggers.sql`
4. `supabase/migrations/20261220000004_security_functions_and_rls.sql`
5. `supabase/migrations/20261220000005_geo_and_atomic_rpcs.sql`
6. `supabase/migrations/20261220000006_security_hardening.sql`
7. `supabase/migrations/20261220000007_final_security_and_transaction_fixes.sql` *(includes the table-level `REVOKE` + column-level `GRANT` fix!)*

If any statement throws an error, **stop immediately** and share the exact PostgreSQL error line so we fix the SQL without weakening RLS.

---

## Step 3 — Run Read-Only Verification SQL

Execute `DATABASE_REVIEW/verify_migrations.sql` in SQL Editor and confirm:
- Extensions: `btree_gist`, `pgcrypto`, `postgis` present.
- **16 base tables** in `public`.
- **0 tables** with `rowsecurity = false`.
- **0 direct write policies** on `orders`, `order_items`, `rentals`, `conversations`, `conversation_members`, `user_roles`.
- **0 `anon` SELECT grants** on `materials.warehouse_address`, `latitude`, `longitude`, `geo_point`.
- `pune_to_mumbai_km` ≈ `118–121`.

---

## Step 4 — Run Strict RLS & Authorization Test Suite

Execute `supabase/tests/rls_authorization_tests.sql` in staging SQL Editor.
- Wrapped in `BEGIN ... ROLLBACK;` so zero test fixtures remain.
- Confirm all 9 `PASS T1`–`PASS T9` notices appear in the Messages tab.

---

## Step 5 — Two-Session Concurrency Tests (SQL Editor Tabs A & B)

### 5A. Concurrent Low-Stock Material Orders
In **Tab A**, seed a material with `quantity = 10` (committed briefly in staging):
- **Tab A:** Start `BEGIN; SELECT public.place_material_order('<mat_id>', 8, 'delivery', 'Site A');` (do **not** commit yet).
- **Tab B:** Immediately run `SELECT public.place_material_order('<mat_id>', 8, 'delivery', 'Site B');` — Tab B **must block** waiting on the `FOR UPDATE` row lock.
- **Tab A:** `COMMIT;` — Tab B must immediately **fail** with `Insufficient stock: requested 8, available 2.`!

### 5B. Concurrent Overlapping Equipment Rental Approvals
Create two overlapping `requested` rentals (`r1`, `r2`) for the same equipment:
- **Tab A:** `BEGIN; SELECT public.update_rental_status('<r1>', 'approved');` (do **not** commit).
- **Tab B:** `SELECT public.update_rental_status('<r2>', 'approved');` — blocks on GiST index lock.
- **Tab A:** `COMMIT;` — Tab B must fail with `Booking conflict: equipment already approved or active during those dates.`!

---

## Step 6 — Data API Column Exposure Check (HTTP / curl)

Replace `<STAGING_URL>` and `<STAGING_PUBLISHABLE_KEY>`:
```powershell
# Expect 200 (safe public columns)
curl -H "apikey: <STAGING_PUBLISHABLE_KEY>" "<STAGING_URL>/rest/v1/materials?select=id,name,approx_latitude,approx_longitude"

# Expect 401/403 (42501 permission denied on private column!)
curl -i -H "apikey: <STAGING_PUBLISHABLE_KEY>" "<STAGING_URL>/rest/v1/materials?select=warehouse_address"
curl -i -H "apikey: <STAGING_PUBLISHABLE_KEY>" "<STAGING_URL>/rest/v1/materials?select=latitude,longitude"
```

After completing Steps 2–6, paste the outputs back here and I will record the real pass/fail results into `DATABASE_TEST_REPORT.md` and `PROJECT_STATUS.md` — and fix any runtime error immediately.
