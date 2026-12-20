# ShilpHub — Staging Database Test Report

**Last Updated:** 2026-12-20  
**Staging Project:** `https://apmdfqjbyujecrvvyvco.supabase.co` (`shilphub-staging`)  
**Production Project:** `nrjjzfsuajsxcfmxddor` — **UNTOUCHED**  
**Staging Config:** `config/env.staging.json` (gitignored; `config/env.json` untouched)  
**Test Accounts Config:** `config/staging_test_accounts.json` (gitignored; template at `config/staging_test_accounts.example.json`)

---

## Verified Live Results

| # | Test Area | Actual Result | Source | Status |
| :-: | :--- | :--- | :--- | :---: |
| 1 | Migrations `001` → `008` applied in staging | All 8 executed successfully (migration `008` fixed `ERROR 42501` on `rentals`) | Staging SQL Editor | **PASS** |
| 2 | PostGIS `ST_Distance` (Pune → Mumbai) | Returned **`120.14 km`** | Staging SQL Editor | **PASS** |
| 3 | `rls_results_table.sql` (`T1`–`T9`) | **9/9 PASS** | Staging SQL Editor | **PASS** |
| 4 | Live Contractor signup/login & dedicated Super Admin provisioning | Verified `profiles`, `user_roles`, and `/admin` access/denial | Live staging web | **PASS** |
| 5 | Safe column projections (`worker_profiles`, `jobs`, `materials`, `equipment`) & nearby RPCs (`find_nearby_workers`, `find_nearby_jobs`, `find_nearby_materials`) + `get_marketplace_profiles` | All returned **`HTTP 200`** | Live PowerShell Data API | **PASS** |
| 6 | `staging_api_and_concurrency_tests.ps1` (`6A-0`–`6A-7`) | **8/8 PASS** (`anon` safe read `HTTP 200`; all 7 private column/table checks `HTTP 401/42501`) | Live PowerShell runner | **PASS** |
| 7 | Private table denials (`anon`, 12/12 tables) & unauthorized `anon` RPC denials (10/10) | All returned **`HTTP 401` (`42501`)** | PowerShell Data API | **PASS** |
| 8 | Flutter build & automated suite | `dart format`: **PASS** (98 files, 0 changed), `flutter analyze`: **0 issues**, `flutter test`: **33/33 PASS**, `flutter build web --dart-define-from-file=config/env.staging.json`: **PASS (`√ Built build\web`)** | Local CLI | **PASS** |

---

## Skipped / Pending (Not Claimed Passed)

| ID | Test Scenario | Status | Requirement |
| :-: | :--- | :---: | :--- |
| **1–4** | Live HTTP simultaneous orders, low-stock race (`FOR UPDATE`), overlapping rental approvals (`23P01`), duplicate order/rental idempotency | **SKIPPED** | Needs local `config/staging_test_accounts.json` with 4 staging Auth users + `staging_seed_test_fixtures.sql` |
| **5, 6B, 7, SUSP-1** | Authenticated Data API checks, authenticated private column denials, cross-user isolation, suspended account block | **SKIPPED** | Same local `config/staging_test_accounts.json` prerequisite |
| **Android** | Native Android build & device smoke test | **SKIPPED** | Android SDK not installed on this machine |
| **Road Routing** | Live road distance/travel duration API (e.g. OpenRouteService) | **SKIPPED** | Requires external routing provider API key stored server-side in a Supabase Edge Function |

---

## Database Changes

- **Zero new migrations required.** All implemented features map directly to existing tables, column grants, RLS policies, and RPCs from migrations `001`–`008`.
- **Production database (`nrjjzfsuajsxcfmxddor`) was not modified.**
