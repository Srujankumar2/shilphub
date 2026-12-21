# ShilpHub — Phase 4 Production Deployment Preparation Report

**Date:** 2026-12-21  
**Workspace:** `M:\Projects\shilphub` (Git HEAD `fbc4a685b58dbbcbdbd8641c40cecfa10830d556`)  
**Production Supabase:** `nrjjzfsuajsxcfmxddor` (`shilphub`, `eu-west-1`, `ACTIVE_HEALTHY`, PG `17.12.0.010`) — **UNMODIFIED**  
**Staging Supabase:** `apmdfqjbyujecrvvyvco` (`shilphub-staging`, `eu-west-1`, `ACTIVE_HEALTHY`, PG `17.12.0.010`) — **CLI linked & verified**  
**Approval Gate:** **STOPPED** before production DB changes, migration history changes, Edge Function deploy, GitHub push, public website deploy, or paid services.

---

## 1. Final Staging Verification Results (`scripts/run_all_tests.ps1`)

**Overall:** **`PASS: 9 | FAIL: 0 | SKIPPED: 1`** (exit code **`0`**)

| Step | Suite | Status | Verified Output |
| :--- | :--- | :---: | :--- |
| 1 | Staging Config | **PASS** | `https://apmdfqjbyujecrvvyvco.supabase.co` (refuses prod) |
| 2 | Dependencies | **PASS** | `Flutter=OK, Node=True, Playwright=True, AndroidSDK=True` |
| 3 | `flutter analyze` | **PASS** | `No issues found!` (`1.8s`) |
| 4 | `flutter test` | **PASS** | `54/54 All tests passed!` (all 8 modules, roles, routes, both AI features, Storage UI/service) |
| 5 | Staging Web Build (`--no-web-resources-cdn`) | **PASS** | `√ Built build\web` |
| 6 | Live Supabase API & Concurrency | **PASS** | All staging API, RLS, isolation, idempotency, concurrency & chat checks passed |
| 6b | Live Storage Security & Functional | **PASS** | `17/17` positive & negative checks passed |
| 7 | Playwright Browser E2E | **PASS** | `17 passed, 10 skipped, 0 failed` (`30.3s`) |
| 8 | Route Rate-Limit HTTP 429 | **PASS** | Attempt 1/2: **`HTTP 400: 17, HTTP 429: 5` (`9.56s`)** |
| 9 | Android Integration Tests | **SKIPPED** | SDK detected (`M:\Android\Sdk`, API 35/36); requires connected emulator/device |

### Rate-Limit Flakiness Fix ([route_rate_limit_test.ps1](supabase/tests/route_rate_limit_test.ps1))
- **Cause:** Fixed 60-second window rollover when earlier live routing tests ran ~50–55s before the burst.
- **Fix:** Added a single confirmatory retry (`$maxAttempts = 2`) triggered **only** when Attempt 1 returns `100% HTTP 400 [code=invalid_coordinates]` (0 external ORS quota used, zero change to production rate-limit logic or `20 req / 60s` threshold).

### Review of the 10 Skipped Playwright Tests
- All **10** skips are **intentional duplicate API tests** on `tablet` (`5`) and `mobile` (`5`) viewports because the identical API/workflow tests already executed and passed on `desktop`:
  1. `invalid login rejected cleanly` (2 skips)
  2. `end-to-end poster location, order, rental, live route, saved address, chat & cleanup` (2 skips)
  3. `suspended account rejected from calculate-route (403) and ordering` (2 skips)
  4. `worker application workflow` (2 skips)
  5. `super_admin audit log read` (2 skips)
- All UI & route-guard browser tests ran and **passed** on all 3 viewports (`desktop`, `tablet`, `mobile`). **Zero missing coverage.**

---

## 2. Production vs. Staging Schema Comparison (Read-Only)

### Tables (16/16 Match)
All 16 core tables exist on **both** staging and production with identical anon RLS exposure:
- Public-read safe tables (`EXISTS(200)`): `worker_profiles`, `jobs`, `materials`, `equipment`
- RLS-protected tables (`EXISTS(RLS/42501)`): `profiles`, `user_roles`, `job_applications`, `orders`, `order_items`, `rentals`, `conversations`, `conversation_members`, `messages`, `saved_addresses`, `reports`, `audit_logs`

### RPCs, Storage, Edge Functions & Secrets
| Component | Staging (`apmdfqjbyujecrvvyvco`) | Production (`nrjjzfsuajsxcfmxddor`) |
| :--- | :---: | :---: |
| `get_marketplace_profiles` | `EXISTS(200)` | `EXISTS(200)` |
| `consume_route_rate_limit` (Migration **009**) | `EXISTS(42501)` | **`MISSING`** |
| Bucket `material-images` (Migration **011**) | **EXISTS** (`Object not found`) | **`MISSING`** (`Bucket not found`) |
| Bucket `equipment-images` (Migration **011**) | **EXISTS** (`Object not found`) | **`MISSING`** (`Bucket not found`) |
| Edge Function `calculate-route` | **ACTIVE** (v5, `verify_jwt: true`) | **`MISSING`** |
| Edge Function `smooth-endpoint` | ACTIVE (v4, unused legacy) | Not present (do not deploy) |
| Secret `OPENROUTESERVICE_API_KEY` | **SET** | **`NOT SET`** |
| Auth (`mailer_autoconfirm`) | Verified | `false` (`external_email=true`, `disable_signup=false`) |
| CLI `supabase_migrations.schema_migrations` | Empty (`remote: ""`) | Empty (`remote: ""`) |

---

## 3. Exact Pending Migrations on Production (`nrjjzfsuajsxcfmxddor`)

**Do NOT blindly execute `001`–`008` on production** — all 16 core tables and `get_marketplace_profiles` already exist on production!

1. **Already Applied (do NOT re-run blindly):** `001`–`008` (verify via SQL query on `pg_proc`/`information_schema` during cutover if needed).
2. **Verify Directly Before Applying:**
   - `20261221000010_rental_concurrency_fix.sql` — inspect `pg_get_functiondef('public.request_equipment_rental'::regprocedure)` / `'public.update_rental_status'::regprocedure` on production; apply if it does not yet include the `010` concurrency fix.
3. **Confirmed MISSING — Apply in Order After Backup & Approval:**
   - `20261220000009_route_rate_limit.sql` (creates `private.route_rate_limits` & `public.consume_route_rate_limit()`)
   - `20261221000011_storage_configuration.sql` (creates `material-images` & `equipment-images` buckets + RLS policies)

### Backup & Rollback Plan (Before Any Production SQL)
1. Take a full Supabase Dashboard **Database Backup** (or `pg_dump` if direct DB password is used) of `nrjjzfsuajsxcfmxddor`.
2. Record exact pre-change row counts and existing function definitions (`pg_get_functiondef`).
3. Apply `009`, (verified `010`), and `011` inside individual transactions (`BEGIN; ... COMMIT;`).
4. **Rollback:** If any step fails, `ROLLBACK` aborts automatically. If post-apply check fails, drop `private.route_rate_limits` / `public.consume_route_rate_limit()` (`009`), restore prior function body (`010`), or delete Storage policies + buckets (`011`) only while empty.

---

## 4. Production Configuration & Edge Function Deployment Commands

### Local Production Config (Verified, Gitignored)
- `config/env.json`: Updated `APP_ENV` from `development` → **`production`** (saved **UTF-8 without BOM**).
- `SUPABASE_URL`: `https://nrjjzfsuajsxcfmxddor.supabase.co`
- `SUPABASE_PUBLISHABLE_KEY`: Verified read-only via `/auth/v1/settings` → **HTTP 200**.
- **Excluded from Git:** `config/env.json`, `config/env.staging.json`, `config/staging_test_accounts.json`, `supabase/.temp/`.

### Production Edge Function Commands *(Run ONLY after approval)*
```powershell
# 1. Set OpenRouteService secret on production (never paste key into Git/chat)
npx.cmd --no-install supabase secrets set OPENROUTESERVICE_API_KEY=<YOUR_KEY> --project-ref nrjjzfsuajsxcfmxddor

# 2. Deploy calculate-route Edge Function
npx.cmd --no-install supabase functions deploy calculate-route --project-ref nrjjzfsuajsxcfmxddor
```
*(Verify Supabase Auth → URL Configuration after hosting deploy: add production HTTPS Site URL & `/**` Redirect URL.)*

---

## 5. Website Hosting Readiness (Vercel / Cloudflare Pages)

- **Production Web Build Verified Locally:**
  - Command: `flutter build web --no-web-resources-cdn --dart-define-from-file=config/env.json`
  - Result: **`√ Built build\web` (`52.9s`, Wasm dry run succeeded, exit code `0`)**
- **SPA Routing & Security Headers:** [vercel.json](vercel.json) (rewrite `/(.*) -> /index.html`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin`) and [web/_redirects](web/_redirects) (`/* /index.html 200`).
- **Zero `localhost` dependencies** in app code, Edge Function, web, or Android configs.
- **Hosting Eligibility & Free-Tier Limits:**
  - **Vercel Hobby ($0/mo):** Personal/non-commercial use only; commercial marketplace use requires Vercel Pro ($20/mo) **or**
  - **Cloudflare Pages ($0/mo):** Permits commercial use with unlimited bandwidth on free tier (recommended if ShilpHub will run commercially).
  - **Supabase Free ($0/mo):** Pauses after 7 days of inactivity; **Pro ($25/mo)** recommended for always-on production with daily backups.

---

## 6. Android APK Readiness

- **SDK:** `android-35` and `android-36` verified at `M:\Android\Sdk`.
- **Permissions (`AndroidManifest.xml`):** `INTERNET`, `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION` (one-shot GPS only; no background location).
- **Release Signing (`android/app/build.gradle.kts`):** Already configured to read `SHILPHUB_KEYSTORE_PATH` and `SHILPHUB_KEYSTORE_PASSWORD` from environment variables (alias `shilphub`). No hardcoded secrets, no debug signing.
- **Remaining Manual Requirements:**
  1. Generate a release keystore **outside the repository** (e.g. `M:\Secrets\shilphub-release.jks`) using `keytool`.
  2. Set `SHILPHUB_KEYSTORE_PATH` and `SHILPHUB_KEYSTORE_PASSWORD` in your local PowerShell session (never commit).
  3. Build APK:
     ```powershell
     flutter build apk --release --dart-define-from-file=config/env.json
     ```
  4. **Physical Device Test:** Enable USB Debugging, connect phone, install `build\app\outputs\flutter-apk\app-release.apk`, verify login, all 8 modules, image upload, one-shot GPS, route map, and chat on mobile data (laptop disconnected).

---

## 7. GitHub Preparation & Commit Plan *(NOT Committed / NOT Pushed)*

Modified/untracked files ready for review:
- `.gitignore` (adds `supabase/.temp/`)
- `supabase/tests/route_rate_limit_test.ps1` (window-rollover-safe confirmatory burst)
- `CLOUD_DEPLOYMENT_READINESS_REPORT.md`
- `PHASE_4_PRODUCTION_DEPLOYMENT_REPORT.md`

**Verified:** Zero secrets, env files, staging account passwords, keystores, `build/`, `node_modules/`, or `supabase/.temp/` files are staged or tracked.

---

## 8. Production Deployment Checklist (Requires Your Explicit Approval)

- [ ] Approve committing & pushing `.gitignore`, `route_rate_limit_test.ps1`, and audit reports to GitHub `main`.
- [ ] Take production Supabase backup (`nrjjzfsuajsxcfmxddor`).
- [ ] Verify `010` state on production, then apply **`009`**, (**`010`** if needed), and **`011`** to production.
- [ ] Set `OPENROUTESERVICE_API_KEY` secret on production and deploy `calculate-route`.
- [ ] Manually provision production `super_admin` account ([ADMIN_PROVISIONING.md](ADMIN_PROVISIONING.md)).
- [ ] Choose hosting (**Cloudflare Pages** free commercial tier or **Vercel**), deploy `build/web`.
- [ ] Configure Supabase Auth **Site URL** and **Redirect URLs** for the live HTTPS domain.
- [ ] Generate Android release keystore, build release APK, and test on a physical Android device with laptop offline.

*Stopped at approval gate. No production modifications, Edge Function deploys, GitHub pushes, or public website deployments were executed.*
