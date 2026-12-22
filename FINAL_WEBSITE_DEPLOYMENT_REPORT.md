# ShilpHub — Final Production Website Validation Report

**Date:** 2026-12-22  
**Workspace:** `M:\Projects\shilphub`  
**Production Website:** `https://shilphub.pages.dev` (Cloudflare Deployment `34849f63`)  
**Production Supabase:** `nrjjzfsuajsxcfmxddor` (`eu-west-1`, `ACTIVE_HEALTHY`, PG `17.12.0.010`)  
**Staging Supabase:** `apmdfqjbyujecrvvyvco` (CLI remains linked to staging — untouched)  
**Legacy Supabase:** `vzqwwravnqtcysnuucvl` (`INACTIVE` — untouched)

---

## 1. Migration `008` Execution & Backups (Production `nrjjzfsuajsxcfmxddor`)

- **Status:** **PASS — Committed transactionally (`BEGIN; ... COMMIT;`, `ON_ERROR_STOP=1`)**
- **Migrations `009`, `010`, `011`:** All preservation checks **PASS**
- **Grants Tightened (Least Privilege):**
  - BEFORE: `M:\Backups\ShilpHub\prod_grants_before_008_20261222_190112.txt` (`128` lines)
  - AFTER: `M:\Backups\ShilpHub\prod_grants_after_008_20261222_190112.txt` (`59` lines)
  - Rollback SQL: `M:\Backups\Shilphub\rollback_008_20261222_190112.sql`
- **Public DB Backup:** `M:\Backups\ShilpHub\shilphub_prod_20261221_194236_public_full.dump` (`147,823` B, `242` TOC entries, SHA-256 verified)
- **CLI Link:** Preserved on staging (`apmdfqjbyujecrvvyvco`).

---

## 2. Consolidated Verification Results

| Suite | Status | Verified Result |
| :--- | :---: | :--- |
| Anonymous Security & RLS (`nrjjzfsuajsxcfmxddor`) | **PASS** | **`19 / 19 PASS`** (4 public tables `200`; 7 private tables `401`; 5 private columns `401`; `consume_route_rate_limit(anon)` `401`; both Storage buckets anon list `[]`) |
| Authenticated Read-Only Prod Smoke (`e2e/prod_auth_smoke.mjs`) | **PASS** | **`13 / 13 PASS`** (`SMOKE_EXIT_CODE=0`) — all 5 roles `JWT=OK`, exact roles (`super_admin`: `[contractor,super_admin]`), `status=active`, all 4 non-admins RLS-filtered to `audit_logs HTTP=200 rows=0`, `super_admin` reads `audit_logs HTTP=200 rows=1`, `POS-PUBLIC-MATERIALS HTTP=200` |
| `flutter analyze` | **PASS** | `No issues found!` (`5.3s`) |
| `flutter test` | **PASS** | **`59 / 59 All tests passed!`** (`22s`) |
| Staging Regression Baseline (`scripts/run_all_tests.ps1`) | **PASS** | **`PASS: 9 | FAIL: 0 | SKIPPED: 1`** (Storage `17/17`, Playwright `17/17`, Rate-limit `HTTP 400: 19, HTTP 429: 3`, Android skipped) |
| 5-Role Isolated Playwright Browser Tests (`shilphub.pages.dev`) | **PARTIAL** | **`PASS: 9 | FAIL: 1`** — all 5 roles loaded with `reload=200`, `postLogoutDenied=true`, **`pageErr=0`**, **`failedReq=0`**, prod-only host `[nrjjzfsuajsxcfmxddor.supabase.co]`, all 4 non-admins redirected from `/admin` to `/admin/access-denied`. **1 non-security finding below** on cold direct `/admin` load for `super_admin`. |
| Production Marketplace Write/Transaction Tests | **BLOCKED** | Not yet approved — see Section 4 plan below. |
| AI Feature Ranking Quality on Prod Data | **BLOCKED** | Production catalogs currently empty (`0` listings); algorithms verified via `59/59` Flutter tests & staging. |

### Exact Verified Finding from Playwright (`/admin` Cold Reload Race)
- Traced `super_admin` visiting `https://shilphub.pages.dev/admin` directly on cold load:
  - Browser received `HTTP 200 /auth/v1/health`, `HTTP 200 /rest/v1/profiles`, and `HTTP 200 /rest/v1/user_roles` cleanly.
  - Because `app_router.dart` redirects `/admin` → `/admin/access-denied` while `authStateProvider` is still initializing, and does **not** reverse-redirect from `/admin/access-denied` → `/admin` once `isAdminAuthorizedProvider` becomes `true`, a **cold direct load / hard refresh** of `/admin` lands on `/admin/access-denied`.
  - Normal in-app navigation (signing in first, then opening `/admin` from Profile) works because `profiles` & `user_roles` are already loaded.
  - **Recommended future fix (not applied — requires separate approval + redeploy):** Show a brief loading state while auth initializes on `/admin*`, or reverse-redirect from `/admin/access-denied` back to `/admin` when `isAdminAuthorizedProvider == true`.

---

## 3. Five Production Test Accounts (Zero Credentials Exposed)

Stored locally in gitignored `config/prod_test_accounts.json` (restricted Windows ACL, never committed or printed):
- `contractor` — `active`, `[contractor]`
- `worker` — `active`, `[worker]`
- `supplier` — `active`, `[supplier]`
- `equipment_owner` — `active`, `[equipment_owner]`
- `super_admin` — `active`, `[contractor, super_admin]` *(promoted via `ADMIN_PROVISIONING.md` with `bootstrap_super_admin` audit log)*

*(After final testing/Android phase, delete `config/prod_test_accounts.json` and deprovision unnecessary temporary test accounts.)*

---

## 4. Controlled Production Transaction Testing Plan (Requires Separate Approval — NOT Executed)

All test records will use prefix **`[PROD_SMOKE_<runTag>]`** and be deleted immediately after verification:

| Step | Actor | Action / Table | Expected Outcome | Cleanup |
| :-: | :--- | :--- | :--- | :--- |
| 1 | `worker` | Insert `worker_profiles` | Safe read returns profile | Delete row by `id` |
| 2 | `contractor` | Insert `jobs` + `worker` inserts `job_applications` | `pending` status enforced; AI matching ranks worker | Delete application, then job |
| 3 | `supplier` | Upload 67-byte PNG to `material-images/<uid>/` + insert `materials` | Public URL `200`; AI material rec ranks listing | Delete row + Storage object |
| 4 | `equipment_owner` | Upload 67-byte PNG to `equipment-images/<uid>/` + insert `equipment` | Public URL `200` | Delete row + Storage object |
| 5 | `contractor` | RPC `place_material_order` (qty `1`) + `update_order_status('cancelled')` | Server total + atomic stock restore | Delete test order items/order |
| 6 | `contractor` | RPC `request_equipment_rental` + `equipment_owner` cancel | Server CEIL pricing + overlap guard | Delete test rental |
| 7 | `contractor` ↔ `supplier` | RPC `get_or_create_direct_conversation` + insert `messages` | Both read; outsider sees `0` rows | Delete message/members/conv |
| 8 | `contractor` | Call `calculate-route` with valid Pune coords | `HTTP 200` + road distance/duration/geometry | None (read-only) |

---

## 5. Final Production Readiness Decision

**Decision: GO (Conditional Only on Optional `/admin` Cold-Reload Fix & Optional Write Smoke Approval)**

- Production website **`https://shilphub.pages.dev`** is **live, HTTPS-secured, zero console/page/network errors, strictly isolated to `nrjjzfsuajsxcfmxddor`, and backed by verified Migrations `008`–`011`, `19/19` anon security checks, `13/13` authenticated prod smoke checks, `59/59` Flutter tests, and `9/9` executable staging suites**.
- **Ready to proceed to the Android release APK / AAB phase** (and/or apply the tiny `/admin` cold-reload UX fix and run the tagged transaction smoke plan if desired).
