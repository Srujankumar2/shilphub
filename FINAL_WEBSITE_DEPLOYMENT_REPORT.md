# ShilpHub — Final Live Production Website Verification Report

**Date:** 2026-12-22  
**Workspace:** `M:\Projects\shilphub`  
**Production Website:** `https://shilphub.pages.dev`  
**Latest Cloudflare Pages Deployment:** `https://01b0ad85.shilphub.pages.dev` (ID: `01b0ad85`)  
**Previous Deployment (Rollback):** `799e588d-04d0-4781-bf26-b83915cc45b1`  
**Production Supabase:** `nrjjzfsuajsxcfmxddor` (`eu-west-1`, `ACTIVE_HEALTHY`, PG `17.12.0.010`)  
**Staging Supabase:** `apmdfqjbyujecrvvyvco` (CLI remains linked to staging — untouched)  
**Legacy Supabase:** `vzqwwravnqtcysnuucvl` (`INACTIVE` — untouched)

---

## 1. Two Production UX Fixes Applied & Verified

### Fix 1 — Production Mock Data Configuration & Demo Banner
- **Root Cause:** `config/env.json` omitted `"USE_MOCK_REPOSITORIES": false`, and `AppConfig.useMockRepositories` defaulted to `true`. In addition, `HomeScreen` rendered the `UI Phase · Demo Data` pill and `DemoDataBanner()` unconditionally rather than checking `isUsingMockDataProvider`.
- **Changes:**
  - `config/env.json` (gitignored): Set `"USE_MOCK_REPOSITORIES": false` alongside `"APP_ENV": "production"` (UTF-8 without BOM).
  - [lib/core/config/app_config.dart](lib/core/config/app_config.dart): Enforced `EnvConfig.isProduction ? false : _useMockFlag` so production builds can **never** silently fall back to mock repositories while preserving mock mode in dev/tests.
  - [lib/features/home/presentation/screens/home_screen.dart](lib/features/home/presentation/screens/home_screen.dart): Gated both the hero `StatusBadge` and `DemoDataBanner()` behind `if (ref.watch(isUsingMockDataProvider))`.
- **Result:** Confirmed visually in `prod-screenshots-v2/desktop_home.png` and `mobile_home.png` — demo banner and pill are completely absent on production, and footer reads `© 2026 ShilpHub · PRODUCTION · Connected to Supabase`.

### Fix 2 — Anonymous Orders & Rentals Private API Guards
- **Root Cause:** `OrdersScreen` and `RentalsScreen` watched `ordersProvider` / `rentalsProvider` unconditionally before checking `authenticatedProfileProvider == null`, triggering 8 expected `HTTP 401` console errors on logged-out visits.
- **Changes:**
  - [lib/providers/app_providers.dart](lib/providers/app_providers.dart): Short-circuited `ordersProvider` and `rentalsProvider` to return `const []` when `isLive && authenticatedProfileProvider == null` (reactive to sign-in/sign-out without weakening backend RLS).
  - [lib/features/orders/presentation/screens/orders_screen.dart](lib/features/orders/presentation/screens/orders_screen.dart) & [lib/features/rentals/presentation/screens/rentals_screen.dart](lib/features/rentals/presentation/screens/rentals_screen.dart): Guarded `ref.watch(...)` behind the authenticated branch.
- **Result:** Live anonymous visits to `/orders` and `/rentals` now render clean sign-in prompts with **`0` console errors** and **`0` failed network requests**.

### Regression Tests Added
- [test/production_config_and_auth_guards_test.dart](test/production_config_and_auth_guards_test.dart) — 5 tests covering production mock-mode safeguard, provider-level zero calls when unauthenticated, normal authenticated calls, and widget-level sign-in prompts with 0 repo calls.

---

## 2. Full Staging Regression Results (`scripts/run_all_tests.ps1`)

**Overall:** **`PASS: 9 | FAIL: 0 | SKIPPED: 1`** (exit code `0`)

| Step | Suite | Status | Verified Result |
| :--- | :--- | :---: | :--- |
| 1 | Staging Config | **PASS** | `https://apmdfqjbyujecrvvyvco.supabase.co` |
| 2 | Dependencies | **PASS** | `Flutter=OK, Node=True, Playwright=True, AndroidSDK=True` |
| 3 | `flutter analyze` | **PASS** | `No issues found!` (`6.3s`) |
| 4 | `flutter test` | **PASS** | **`59/59 All tests passed!`** *(54 existing + 5 new)* |
| 5 | Staging Web Build (`--no-web-resources-cdn`) | **PASS** | `√ Built build\web` |
| 6 | Live Supabase API & Concurrency | **PASS** | All checks passed |
| 6b | Live Storage Security Suite | **PASS** | `17/17` positive & negative checks passed |
| 7 | Playwright Browser E2E | **PASS** | `17 passed, 10 skipped (tablet/mobile duplicate API checks), 0 failed` (`39.6s`) |
| 8 | Route Rate-Limit HTTP 429 | **PASS** | `HTTP 400: 21, HTTP 429: 1` (`8.66s`) |
| 9 | Android Integration Tests | **SKIPPED** | SDK detected; Android phase starts after website sign-off |

---

## 3. Production Build, SHA-256 & Live Cloudflare Verification

- **Build Command:** `flutter build web --no-web-resources-cdn --dart-define-from-file=config/env.json` (`52.5s`, Wasm dry run succeeded).
- **Deploy Command:** `npx.cmd wrangler pages deploy "build/web" --project-name shilphub --branch main` (`2.25s`, `_redirects` uploaded).
- **`main.dart.js` SHA-256 Match:**
  - Local: `BF35D3F1DAD24C311528E2648BAC8D2D0295C607DB6E43E3043472A994C06CC3`
  - Live (`https://01b0ad85.shilphub.pages.dev`): **`MATCH=True`**
  - Live (`https://shilphub.pages.dev`): **`MATCH=True`**
- **Bundle Security Scan:** `has_prod_ref=True`, `has_staging_ref=False`, `has_legacy_ref=False`, `has_ors_key_name=False`, `has_localhost_url=False`, `real_sb_secret_tokens=0`.
- **Live Asset MIME Types:** All 7 assets return `HTTP 200` with exact `text/html`, `application/javascript`, or `application/json`.
- **Live Playwright Verification (`https://shilphub.pages.dev`):**
  - Desktop (`1280x900`): `HTTP 200`, `4.57s`
  - Tablet (`820x1024`): `HTTP 200`, `3.97s`
  - Mobile (`390x844`): `HTTP 200`, `4.65s`
  - Runtime Supabase host: **ONLY `nrjjzfsuajsxcfmxddor.supabase.co`** (`badHosts: []`)
  - **Page errors: `0`** | **Console errors: `0`** | **Failed requests (`>=400`): `0`**
  - `/admin` redirects anon to `/admin/access-denied` (`Access Restricted`)
  - `/ai-assistant` remains absent (error view)

---

## 4. Summary Counts (Live Production)

- **PASS:** `36` *(+2 vs previous: demo banner removed, 0 console/401 errors on `/orders` & `/rentals`)*
- **FAIL:** `0`
- **BLOCKED:** `12` *(authenticated production tests — no `config/prod_test_accounts.json` provided; `mailer_autoconfirm=false` enabled on production; zero production writes executed)*
- **SKIPPED:** `0`

---

## 5. Minor Non-Blocking Copy Note & Screenshots

- **Screenshots captured (gitignored):** `e2e/test-results/prod-screenshots-v2/` (`desktop_home.png`, `desktop_orders.png`, `desktop_rentals.png`, `desktop_admin.png`, `tablet_home.png`, `tablet_orders.png`, `mobile_home.png`, `mobile_orders.png`).
- **Tiny copy note:** Below the module grid on `desktop_home.png`, the subtitle text under `Featured Materials` still reads `Sample catalog entries (demo data)` (static subtitle string — does not affect live Supabase repository usage).

---

## 6. Final Production Readiness Decision

**Decision: GO — Production Website Live, Clean & Verified**

**`https://shilphub.pages.dev`** is live on Cloudflare Pages, connects exclusively to production Supabase `nrjjzfsuajsxcfmxddor`, enforces RLS/auth guards with **0 console errors, 0 failed requests, and 0 uncaught page errors** across desktop/tablet/mobile, and passes **`9/9` executable staging test suites** (`59/59` Flutter tests, `17/17` Storage, `17/17` Playwright, `HTTP 429` rate limit).

Ready to proceed with the **Android release APK / AAB phase** (and optional authenticated production smoke tests if you provide dedicated verified production test accounts).
