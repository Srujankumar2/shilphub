# ShilpHub — Staging Database Test Report

**Date Prepared:** 2026-12-20  
**Target:** Disposable Supabase staging project (`shilphub-staging`) — **Production project `nrjjzfsuajsxcfmxddor` UNTOUCHED.**  
**Execution Status:** **NOT YET EXECUTED** (no Supabase staging credentials, local PostgreSQL, Docker, or Supabase CLI are available inside this environment).

> Per project policy, **no static check is reported as a runtime pass**. Update each row below with real SQL Editor / HTTP outputs after running `STAGING_TEST_GUIDE.md`.

---

## Pre-Staging Static Catch Fixed Before Execution

- **Fixed in `20261220000007_final_security_and_transaction_fixes.sql`:** Supabase grants table-level `INSERT`/`UPDATE` to `anon`/`authenticated` by default, which renders column-only `REVOKE INSERT (col)` ineffective in PostgreSQL. Added explicit table-level `REVOKE INSERT, UPDATE, DELETE, TRUNCATE` followed by strict column-level `GRANT INSERT (...)` / `GRANT UPDATE (...)` excluding `geo_point`, `approx_geo_point`, `approx_latitude`, and `approx_longitude`.
- **Fixed in `supabase/tests/rls_authorization_tests.sql`:** Added explicit `instance_id`, `aud`, `role`, `encrypted_password`, and `email_confirmed_at` fields on synthetic `auth.users` inserts for GoTrue compatibility.

---

## Required Runtime Verification Checklist

| # | Test Area | Expected Result | Actual Staging Result |
| :-: | :--- | :--- | :---: |
| 1 | Migrations `001` → `007` apply cleanly | Zero SQL errors | Pending staging run |
| 2 | All 16 application tables created | 16 base tables in `public` | Pending staging run |
| 3 | RLS enabled on every table | `0` tables with `rowsecurity = false` | Pending staging run |
| 4 | Extensions & PostGIS math | `pgcrypto`, `postgis`, `btree_gist`; Pune→Mumbai ≈ 118–121 km | Pending staging run |
| 5 | Public marketplace Data API access | `200 OK` on safe columns (`approx_*`) | Pending staging run |
| 6 | Sensitive column denial via Data API | `42501` on `warehouse_address`, `yard_address`, `latitude`, `longitude`, `geo_point` | Pending staging run |
| 7 | Secure profile creation & role guard | Rogue `super_admin` signup downgraded to `contractor` | Pending staging run |
| 8 | Super Admin privilege & last-admin lock | Last active admin cannot suspend/revoke self | Pending staging run |
| 9 | Private conversation isolation | Deduplicated DMs; self-join rejected (`42501`) | Pending staging run |
| 10 | Private `saved_addresses` isolation | Zero cross-user reads | Pending staging run |
| 11 | Account suspension enforcement | Suspended user & suspended admin blocked from writes | Pending staging run |
| 12 | Server-side rental pricing (`CEIL`) | 25h daily booking → 2 days billed at DB price | Pending staging run |
| 13 | Material stock deduction & restoration | Deducts once, restores once on cancel, rejects double cancel | Pending staging run |
| 14 | Duplicate transaction prevention | Matching `idempotency_key` returns same order/rental ID | Pending staging run |
| 15 | Equipment booking overlap conflict | Concurrent overlapping approval rejected (`Booking conflict:`) | Pending staging run |
| 16 | Protected `audit_logs` | `log_admin_event` revoked (`42501`); immutable rows | Pending staging run |
| 17 | Two-session concurrent low-stock orders | Second session blocks on `FOR UPDATE`, fails `Insufficient stock` | Pending staging run |

---

## Remaining Issues / Blockers

- Requires user to create disposable `shilphub-staging` project in Supabase Dashboard and run `STAGING_TEST_GUIDE.md` (or provide staging project URL + CLI access if desired; never share production `service_role` keys).
- Android SDK remains not installed.
