# ShilpHub — Cloud Deployment Readiness Report

**Date:** 2026-12-21  
**Workspace:** `M:\Projects\shilphub` (Git HEAD `fbc4a685b58dbbcbdbd8641c40cecfa10830d556`)  
**Production Supabase:** `nrjjzfsuajsxcfmxddor` (`shilphub`, `eu-west-1`, `ACTIVE_HEALTHY`, PG `17.12.0.010`) — **UNTOUCHED (read-only inspected only)**  
**Staging Supabase:** `apmdfqjbyujecrvvyvco` (`shilphub-staging`, `eu-west-1`, `ACTIVE_HEALTHY`, PG `17.12.0.010`) — **CLI linked**  
**Legacy Supabase:** `vzqwwravnqtcysnuucvl` (`ShilpHub`, `ap-southeast-2`, `INACTIVE`, PG `17.6.1.155`)

---

## 1. Completed Tasks

- **Task 1 — Configuration & Localhost Audit:** Verified `config/env.json`, `config/env.staging.json`, `vercel.json`, `web/_redirects`, `web/index.html`, and `android/app/build.gradle.kts`. Confirmed **zero `localhost` / `127.0.0.1` dependencies** in `lib/`, `supabase/functions/`, `web/`, and `android/`. Added `supabase/.temp/` to `.gitignore` (`M .gitignore`).
- **Task 2 — Staging Safety Audit:** Audited all occurrences of `nrjjzfsuajsxcfmxddor` and legacy `vzqwwravnqtcysnuucvl` across the repo. Confirmed **every** script/test reference to `nrjjzfsuajsxcfmxddor` is either an explicit runtime abort guard (`scripts/run_all_tests.ps1`, `e2e/shilphub.spec.ts`, `route_rate_limit_test.ps1`, `staging_api_and_concurrency_tests.ps1`, `storage_security_tests.ps1`) or a SQL header warning (`rls_results_table.sql`, `staging_seed_test_fixtures.sql`). Zero legacy project references remain in code.
- **Task 3 — Supabase Cloud Verification:** Located and ran **Supabase CLI 3.7.0** (`npx.cmd --no-install supabase`), linked to staging (`apmdfqjbyujecrvvyvco`), and inspected migration history, Edge Functions, and secret *names* (read-only) on both staging and production.
- **Task 4 — Staging Application & Security Testing:** Executed `scripts/run_all_tests.ps1` end-to-end against staging (`apmdfqjbyujecrvvyvco`) covering Auth/Roles, all 8 core modules, both approved AI features, Image Storage (`17/17`), Playwright desktop/tablet/mobile (`17/17`), route calculation, and security/concurrency. Re-verified `route_rate_limit_test.ps1` cleanly.
- **Task 5 — Web & Android Deployment Preparation:** Verified `vercel.json` (SPA rewrite + `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`), `web/_redirects` (Cloudflare Pages SPA fallback), `build/web` built with `--no-web-resources-cdn`, Android SDK `android-35` & `android-36`, `AndroidManifest.xml` (one-shot GPS only, no background location), and `android/app/build.gradle.kts` (`release` signing config driven by `SHILPHUB_KEYSTORE_PATH` / `SHILPHUB_KEYSTORE_PASSWORD` env vars — no hardcoded secrets).
- **Task 6 — GitHub Security Audit:** Verified zero tracked secret files, zero tracked `build/`/`node_modules/`/`playwright-report/`, and `supabase/.temp/` now ignored.

---

## 2. Test Results Summary

| Step | Suite | Result | Details |
| :--- | :--- | :---: | :--- |
| 1 | Staging Config | **PASS** | Verified `apmdfqjbyujecrvvyvco` (refuses prod) |
| 2 | Dependencies | **PASS** | `Flutter=OK, Node=True, Playwright=True, AndroidSDK=True` |
| 3 | `flutter analyze` | **PASS** | `No issues found!` (`5.3s`) |
| 4 | `flutter test` | **PASS** | All unit/widget/route/role/AI/Storage tests passed (`54/54`) |
| 5 | Web Build (`--no-web-resources-cdn`) | **PASS** | `√ Built build\web` |
| 6 | Live Supabase API & Concurrency | **PASS** | All staging API, RLS, isolation, idempotency, concurrency & chat checks passed |
| 6b | Live Storage Security & Functional | **PASS** | All 17 positive & negative Storage checks passed |
| 7 | Playwright Browser E2E | **PASS** | `17 passed, 10 skipped (tablet/mobile duplicate API checks), 0 failed` (`35.3s`) |
| 8 | Route Rate-Limit HTTP 429 | **PASS on re-run** | Unified run straddled 60s fixed window (`HTTP 400: 22`); immediate re-run: **`HTTP 400: 5, HTTP 429: 17` (`7.59s`)** |
| 9 | Android Integration Tests | **SKIPPED** | SDK detected (`M:\Android\Sdk`, API 35/36); requires connected emulator/device |

---

## 3. Issues Discovered & Fixed

1. **Fixed — `supabase/.temp/` was untracked and unignored:** Added `supabase/.temp/` to `.gitignore` (`git check-ignore -v` now confirms `.gitignore:23:supabase/.temp/`).
2. **Action Required Before Prod Build — `config/env.json` has `APP_ENV=development`:** Points at production ref `nrjjzfsuajsxcfmxddor`, so `APP_ENV` must be updated to `production` prior to building production Web/Android artifacts.
3. **Critical Finding — Empty CLI Migration History on Both Projects:** `supabase migration list` shows `remote: ""` for all 11 local migrations (`20261220000001`–`20261221000011`) on **both** staging and production because staging migrations were applied via SQL Editor. **Do NOT run `supabase db push` blindly on staging** (use `migration repair --status applied` if switching staging to CLI tracking). Inspect production schema directly before applying migrations.
4. **Gap — Production Edge Function & Secret Missing:**
   - Staging has `calculate-route` (`ACTIVE`, v5, `verify_jwt: true`), `smooth-endpoint` (`ACTIVE`, v4 — unused/legacy test function), and `OPENROUTESERVICE_API_KEY` secret set.
   - Production has **0 Edge Functions** deployed and **no `OPENROUTESERVICE_API_KEY`** secret set.
5. **Observation — SQL File Guards:** `rls_results_table.sql` and `staging_seed_test_fixtures.sql` rely on header comment warnings rather than programmatic DB checks (PowerShell/Playwright scripts all enforce hard runtime aborts).
6. **Test Timing Observation:** `route_rate_limit_test.ps1` failed once inside `run_all_tests.ps1` due to a 60-second fixed-window boundary rollover (`elapsed=9.78s`), then passed immediately (`HTTP 400: 5, HTTP 429: 17`) on re-run.

---

## 4. Security Verification

- **No secrets tracked in Git:** Verified `git ls-files` contains zero `.env`, `env.json`, `env.staging.json`, `staging_test_accounts.json`, `.jks`, `.keystore`, `key.properties`, or `supabase/.temp/` files.
- **No `localhost` dependencies** in app code, Edge Function, web, or Android configs.
- **Android release signing** uses environment variables (`SHILPHUB_KEYSTORE_PATH`, `SHILPHUB_KEYSTORE_PASSWORD`) — no debug signing and no hardcoded passwords.
- **Android permissions** strictly limited to `INTERNET`, `ACCESS_COARSE_LOCATION`, and `ACCESS_FINE_LOCATION` (no `ACCESS_BACKGROUND_LOCATION`).
- **Role/RLS/Storage/Rate-limit protections** all verified live on staging.

---

## 5. Website & Android Release Readiness

- **Flutter Web (Staging — Vercel / Cloudflare Pages):** **READY.** `build/web` built with `--no-web-resources-cdn`; `vercel.json` and `web/_redirects` preconfigured with SPA rewrites and security headers. Operates 100% independently of localhost.
- **Flutter Web (Production):** **PENDING** (requires `APP_ENV=production` in `config/env.json`, production DB migrations, `OPENROUTESERVICE_API_KEY` secret, `calculate-route` deploy, Auth redirect URLs, and hosting deploy).
- **Android Application:** **READY FOR KEYSTORE + DEVICE TEST.** SDK 35/36 installed at `M:\Android\Sdk`; Gradle release signing config ready. Needs release keystore generation (kept outside Git), `SHILPHUB_KEYSTORE_*` env vars set, emulator/device `integration_test`, and `flutter build apk --release --dart-define-from-file=config/env.json`.

---

## 6. Estimated Hosting Costs (Starter / Low-Traffic)

| Service | Free Tier | Notes |
| :--- | :--- | :--- |
| **Vercel Hobby** *(or Cloudflare Pages)* | **$0/mo** | Vercel Hobby is for non-commercial/personal use; **Cloudflare Pages** permits commercial use with unlimited bandwidth on free tier. |
| **Supabase Free Plan** | **$0/mo** | Up to 2 active projects, 500 MB DB, 1 GB Storage, 50K MAUs *(projects pause after 7 days of inactivity)*. Pro plan is **$25/mo** for production uptime/no-pause & backups. |
| **OpenRouteService (HeiGIT)** | **$0/mo** | Standard free API quota; server-side rate-limited (`20 req / 60s`). |
| **Custom Domain (optional)** | **~$10–15/yr** | Optional; default `*.vercel.app` / `*.pages.dev` URLs are free. |

---

## 7. Clean Git Commit Plan (Awaiting Approval — NOT Committed/Pushed)

Only **1 file** is currently modified in `M:\Projects\shilphub`:
- `.gitignore` (adds `supabase/.temp/`)
- *(Plus this new untracked report: `CLOUD_DEPLOYMENT_READINESS_REPORT.md`)*

No configuration files, tokens, passwords, keystores, or `supabase/.temp/` files will be staged.

---

## 8. Remaining Manual Steps & Production Cutover Checklist

*(Do NOT execute until explicitly approved:)*
1. Confirm `config/env.json` is updated from `APP_ENV=development` to `APP_ENV=production`.
2. **Back up** production Supabase (`nrjjzfsuajsxcfmxddor`) and inspect whether any tables already exist.
3. Apply migrations `20261220000001`–`20261221000011` in strict order on production (and optionally mark staging migrations `001`–`011` as applied via `supabase migration repair` so CLI stays in sync).
4. Manually provision the production `super_admin` account per [ADMIN_PROVISIONING.md](ADMIN_PROVISIONING.md).
5. Set `OPENROUTESERVICE_API_KEY` secret on production and deploy `calculate-route` Edge Function (`--project-ref nrjjzfsuajsxcfmxddor`). Optionally remove unused `smooth-endpoint` from staging.
6. Deploy `build/web` (built with `config/env.json` and `--no-web-resources-cdn`) to Vercel (or Cloudflare Pages for commercial eligibility).
7. Add deployed HTTPS domain to Supabase Auth **Site URL** and **Redirect URLs**.
8. Generate Android release keystore (store safely outside repo), set `SHILPHUB_KEYSTORE_PATH` & `SHILPHUB_KEYSTORE_PASSWORD`, run `flutter test integration_test` on a device/emulator, and build the release APK.
9. Pause or delete legacy inactive Supabase project `vzqwwravnqtcysnuucvl` only when confirmed unneeded.

*No production database changes, deployments, or Git pushes were executed.*
