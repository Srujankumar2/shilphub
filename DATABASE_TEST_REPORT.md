# ShilpHub — Staging Database Test Report

**Last Updated:** 2026-12-20  
**Staging Project:** `https://apmdfqjbyujecrvvyvco.supabase.co` (`shilphub-staging`)  
**Production Project:** `nrjjzfsuajsxcfmxddor` — **UNTOUCHED**  

---

## Latest Live Staging Results (`staging_api_and_concurrency_tests.ps1`)

**Totals:** **`PASS: 35 | FAIL: 1 | SKIPPED: 3`**

| Group | IDs | Actual Result | Status |
| :--- | :--- | :--- | :---: |
| Anon Safe & Private Columns | `6A-0`–`6A-7` | Safe `materials` `HTTP 200`; all 7 private cols/tables `HTTP 401 (42501)` | **PASS (8/8)** |
| Auth Data API & Write Blocks | `5-1`–`5-9` | Own profile, safe browse, RPCs `HTTP 200`; direct `orders` insert, `admin_assign_role`, `log_admin_event` blocked | **PASS (9/9)** |
| Auth Private Column Denials | `6B-1`–`6B-6` | All 6 exact address/coord/geo cols denied `HTTP 403 (42501)` | **PASS (6/6)** |
| Rental Idempotency & Overlap Race | `4B`, `3` | Duplicate rental same UUID + CEIL pricing; parallel approvals: 1 approved, 1 `Booking conflict` | **PASS (2/2)** |
| Cross-User Record Isolation | `7-1`, `7-2`, `7-4` | Other profiles, supplier `saved_address`, unrelated rental all returned `0` rows | **PASS (3/3)** |
| Chat Positive + Negative Isolation | `7-5A`, `7-5B`, `7-5` | Send `HTTP 201`; supplier `1` match, owner `1` match; outsider `0` rows | **PASS (3/3)** |
| OpenRouteService Edge Function | `RT-1`, `RT-2`, `RT-3` | Unauth `401`; valid Pune route **`5.31 km`, `5 min`, `130 pts`** (`HTTP 200`); invalid coords `400` | **PASS (3/3)** |
| Account Suspension Enforcement | `SUSP-1` | Suspended user blocked from placing order (`Active authenticated account required`) | **PASS (1/1)** |
| Material Order Idempotency | `4A` | Fixture material stock depleted to `0.000` from prior manual website test → returned `Insufficient stock` | **FAIL (fixture depleted)** |
| Material Concurrency & Order Isolation | `1`, `2`, `7-3` | Skipped due to fixture stock `0.000` (re-run `staging_seed_test_fixtures.sql` to reset to `10.000`) | **SKIPPED** |

---

## Previously Verified Checks

- Migrations `001`–`008` in `shilphub-staging`: **PASS**
- PostGIS `ST_Distance` (Pune → Mumbai): **PASS (`120.14 km`)**
- `rls_results_table.sql` (`T1`–`T9`): **PASS (`9/9`)**
- Flutter automated suite: `dart format` (`99 files, 0 changed`), `flutter analyze` (**`0 issues`**), `flutter test` (**`37/37 PASS`**), `flutter build web --dart-define-from-file=config/env.staging.json` (**`√ Built build\web`**)

---

## New Versioned Migration Drafted (Not Yet Applied)

- `supabase/migrations/20261220000009_route_rate_limit.sql`: Adds `private.route_rate_limits` and atomic `public.consume_route_rate_limit(p_max_requests, p_window_seconds)` for concurrency-safe per-user rate limiting in `calculate-route`. Apply to **staging first** before redeploying the hardened Edge Function.

---

## Environment Guardrails

- Production (`nrjjzfsuajsxcfmxddor` / `config/env.json`) was **not modified**.
- Migrations `001`–`008` were **not re-run**.
- Android SDK is **not installed** on this machine (APK build pending).
