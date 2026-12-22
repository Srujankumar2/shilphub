# ShilpHub — Final Website Validation & Production Sign-Off Report

**Date:** 2026-12-22  
**Project:** ShilpHub — *Connecting Construction. Building Together.* *(formerly BuildConnect)*  
**Workspace:** `M:\Projects\shilphub`  
**Production Website:** `https://shilphub.pages.dev`  
**Latest Cloudflare Deployment:** `https://34849f63.shilphub.pages.dev` (ID: **`34849f63`**)  
**Previous Rollback Deployments:** `01b0ad85`, `799e588d-04d0-4781-bf26-b83915cc45b1`  
**Production Supabase:** `nrjjzfsuajsxcfmxddor` (`eu-west-1`, `ACTIVE_HEALTHY`, PG `17.12.0.010`)  
**Staging Supabase:** `apmdfqjbyujecrvvyvco` (CLI remains linked to staging — untouched)  
**Legacy Supabase:** `vzqwwravnqtcysnuucvl` (`INACTIVE` — untouched)

---

## 1. Executive Summary

All public-facing production website defects, stale demo/Phase-10 labels, configuration safeguards, and anonymous `HTTP 401` console errors are **resolved, regression-tested, deployed live to Cloudflare Pages, and visually verified** with **0 page errors, 0 console errors, and 0 failed network requests (`>=400`)** across desktop, tablet, and mobile.

Production authenticated read/write smoke tests using dedicated production accounts remain **`BLOCKED`** pending your explicit approval of the 5-account provisioning plan in Section 17 (since `auth_users_count = 0` and `mailer_autoconfirm = false` on production).

---

## 2. Final Architecture & Scope

- **Shared Codebase:** Flutter 3.50.3 / Dart 3.14.3, Riverpod, `go_router`, Supabase (`PostgreSQL 17` + `PostGIS` + `Auth` + `Realtime` + `RLS` + `Storage` + `Edge Functions`).
- **8 Approved Core Modules:** Workers, Jobs, Materials, Suppliers, Equipment, Rentals, Orders, Chat.
- **5 Internal Roles:** `contractor`, `worker`, `supplier`, `equipment_owner` (public registration), `super_admin` (trusted manual provisioning only).
- **2 Approved AI Features:** Rule-based, explainable scoring engines (`ExplainableRecommendationEngine` — **not** trained ML models, no LLMs, no paid APIs).
- **Removed Features (verified absent):** Projects, AI Assistant/chatbot, AI Delay Prediction, AI Cost Estimation, CCTV Safety Detection.

---

## 3. Production Environment & Bundle Verification

- `config/env.json` (gitignored, UTF-8 without BOM): `APP_ENV=production`, `USE_MOCK_REPOSITORIES=false`, `SUPABASE_URL=https://nrjjzfsuajsxcfmxddor.supabase.co`, `sb_publishable_` key.
- Build command: `flutter build web --no-web-resources-cdn --dart-define-from-file=config/env.json` (`77.0s`, Wasm dry run succeeded).
- Deploy command: `npx.cmd wrangler pages deploy "build/web" --project-name shilphub --branch main` (`2.26s`, `_redirects` uploaded).
- **`main.dart.js` SHA-256 Match:**
  - Local: `D41A3AB08EBDF6DDDADDEAB29FF928A18A6F48DB49B73778AFD6D9336A4809D3`
  - Live (`https://34849f63.shilphub.pages.dev`): **`MATCH=True`**
  - Live (`https://shilphub.pages.dev`): **`MATCH=True`**
- **Bundle Scan:** `has_prod_ref=True`, `has_staging_ref=False`, `has_legacy_ref=False`, `has_ors_key_name=False`, `has_localhost_url=False`, `real_sb_secret_tokens=0`, `stale_demo_catalog_text=False`, `new_featured_materials_text=True`.

---

## 4. Remaining Demo & Phase-10 Text Removed

| File | Previous Text | Updated Production Text |
| :--- | :--- | :--- |
| `lib/features/home/presentation/screens/home_screen.dart:299` | `Sample catalog entries (demo data)` | `Explore materials from registered suppliers.` |
| `lib/features/home/presentation/screens/home_screen.dart:364` | `Sample contractor postings (demo data)` | `Explore open job postings from contractors.` |
| `lib/features/home/presentation/screens/home_screen.dart:432` | `Sample equipment owner listings (demo data)` | `Explore equipment listed by verified owners.` |
| `lib/features/home/presentation/screens/home_screen.dart:500` | `Two integrated backend AI features scheduled for Phase 10 (not yet live).` | `Two transparent rule-based recommendation features built directly into the marketplace.` |
| `lib/features/home/presentation/screens/home_screen.dart:669` | `Preview · Phase 10` | `Rule-Based` |
| `lib/features/how_it_works/presentation/screens/how_it_works_screen.dart:44` | `AI-Assisted Decisions (Phase 10)` | `AI-Assisted Decisions (Rule-Based)` |
| `lib/features/suppliers/presentation/screens/supplier_detail_screen.dart:107` | `Catalog listings from this supplier (demo data)` | `Catalog listings from this supplier.` |
| `lib/core/widgets/marketplace_ui.dart:380` | `$title · Preview (Phase 10)` | `$title` |

*(Intentional `DemoDataBanner` text in `marketplace_ui.dart:112` is preserved strictly for dev/tests when `isUsingMockDataProvider == true`.)*

---

## 5. Authentication, Role & Module Verification Matrix

| Area / Module | Staging (`apmdfqjbyujecrvvyvco`) | Production Public (`shilphub.pages.dev`) | Production Authenticated |
| :--- | :---: | :---: | :---: |
| Auth / Roles (`4` public + `super_admin`) | **PASS** | **PASS** (`/login`, `/register`, `/admin/access-denied`) | **BLOCKED** *(awaiting approval)* |
| Workers | **PASS** | **PASS** (`HTTP 200`, empty live catalog) | **BLOCKED** |
| Jobs (+ Applications) | **PASS** | **PASS** (`HTTP 200`, empty live catalog) | **BLOCKED** |
| Materials (+ Storage upload) | **PASS** (`17/17` Storage) | **PASS** (`HTTP 200`, `No matching materials` live empty state) | **BLOCKED** |
| Suppliers | **PASS** | **PASS** (`HTTP 200`) | **BLOCKED** |
| Equipment (+ Storage upload) | **PASS** (`17/17` Storage) | **PASS** (`HTTP 200`) | **BLOCKED** |
| Rentals (+ overlap concurrency) | **PASS** | **PASS** (`HTTP 200`, clean sign-in prompt, `0` 401 errors) | **BLOCKED** |
| Orders (+ idempotency/stock restore) | **PASS** | **PASS** (`HTTP 200`, clean sign-in prompt, `0` 401 errors) | **BLOCKED** |
| Chat (user-to-user DM) | **PASS** | **PASS** (`HTTP 200`) | **BLOCKED** |
| AI Worker–Job Matching (rule-based) | **PASS** (`59/59` Flutter) | **PASS** (UI copy updated, live repo active) | **BLOCKED** |
| AI Material & Supplier Rec (rule-based) | **PASS** (`59/59` Flutter) | **PASS** (UI copy updated, live repo active) | **BLOCKED** |
| OpenRouteService Routing + Rate Limit | **PASS** (`HTTP 400: 19, HTTP 429: 3`) | **PASS** (`OPTIONS 200`, unauth `POST 401`) | **BLOCKED** |

---

## 6. Security Verification Matrix

- **Anonymous RLS / Column Grants (Prod):** **PASS** — 4 public tables `HTTP 200`; all 12 private tables & 6 private columns `HTTP 401`; `consume_route_rate_limit(anon)` `HTTP 401 (42501)`.
- **Storage Buckets (Prod):** **PASS** — `material-images` & `equipment-images` exist; anon list `[]`; anon upload denied (`400`).
- **Admin Route Guard (Prod):** **PASS** — `/admin` redirects anon to `/admin/access-denied`.
- **Bundle Secret Scan (Prod):** **PASS** — `0` real `sb_secret_*` tokens, `0` JWTs, `0` `OPENROUTESERVICE_API_KEY`, `0` staging/legacy/localhost URLs.
- **Email Confirmation (Prod):** **PASS** — `mailer_autoconfirm=false` (preserved globally).
- **CLI Isolation:** **PASS** — Local Supabase CLI remains linked to staging (`apmdfqjbyujecrvvyvco`).

---

## 7. Test Results & Counts

### Staging Regression (`scripts/run_all_tests.ps1`)
- **PASS:** `9` (`Config`, `Deps`, `flutter analyze` `0 issues`, `flutter test` **`59/59`**, `Web Build`, `Live Supabase`, `Storage 17/17`, `Playwright 17/17`, `Rate-Limit HTTP 429`)
- **FAIL:** `0`
- **SKIPPED:** `1` (`Android Tests` — Android phase starts after website sign-off)
- *(10 skipped Playwright items are intentional duplicate tablet/mobile API checks that already passed on desktop.)*

### Live Production Verification (`https://shilphub.pages.dev`, Deployment `34849f63`)
- **PASS:** `38` *(HTTPS, MIME types, SHA-256 match, bundle scan, 13 SPA routes, desktop `7.4s`, tablet `7.4s`, mobile `5.9s`, `0` page errors, `0` console errors, `0` failed requests, prod-only Supabase host, demo banner absent, stale demo/Phase-10 labels removed, anon `/orders` & `/rentals` guards, `/admin` protection, `/ai-assistant` absent, anon RLS/Storage/Edge Function checks)*
- **FAIL:** `0`
- **BLOCKED:** `12` *(authenticated production tests — pending approval of Section 8 provisioning plan)*
- **SKIPPED:** `0`

### Screenshots Captured (Gitignored)
- `e2e/test-results/prod-screenshots-v3/` (`desktop_home.png`, `desktop_materials.png`, `tablet_home.png`, `mobile_home.png`) — visually verified clean copy (`Explore materials from registered suppliers.`, `AI Material & Supplier Recommendation (Rule-Based)` without `Phase 10`).

---

## 8. Proposed Production Test Account Provisioning Plan (Awaiting Approval — NO Passwords Displayed)

Current production `auth.users` count: **`0`** (zero duplicates exist).

| Role | Proposed Test Email | Provisioning Method | Scope |
| :--- | :--- | :--- | :--- |
| `contractor` | `contractor.prodtest@<your-domain>` | Public signup / Supabase Auth Dashboard (email confirmed) | Read/verify contractor flows |
| `worker` | `worker.prodtest@<your-domain>` | Public signup / Supabase Auth Dashboard (email confirmed) | Read/verify worker flows |
| `supplier` | `supplier.prodtest@<your-domain>` | Public signup / Supabase Auth Dashboard (email confirmed) | Read/verify supplier flows |
| `equipment_owner` | `owner.prodtest@<your-domain>` | Public signup / Supabase Auth Dashboard (email confirmed) | Read/verify owner flows |
| `super_admin` | `admin.prodtest@<your-domain>` | Trusted manual SQL per [ADMIN_PROVISIONING.md](ADMIN_PROVISIONING.md) *(never via public signup)* | Protected `/admin` & audit logs |

- Credentials will be stored only in gitignored `config/prod_test_accounts.json` (never printed or committed) and removed after sign-off if desired.
- Production test cleanup: delete only explicitly tagged test records/objects (zero customer data touched).

---

## 9. Rollback Instructions

If any issue is discovered on deployment `34849f63`:
- In **Cloudflare Dashboard → Workers & Pages → `shilphub` → Deployments**, click **Rollback** on previous deployment **`01b0ad85`** (or `799e588d-04d0-4781-bf26-b83915cc45b1`).

---

## 10. Final Production Readiness Decision

**Decision: CONDITIONAL GO (Website Live, Clean & Verified — Ready for Android APK/AAB Phase)**

- Public website **`https://shilphub.pages.dev`** is live, HTTPS-secured, zero console/network/page errors, zero misleading demo/Phase-10 labels, strictly connected to production Supabase `nrjjzfsuajsxcfmxddor`, and backed by `9/9` passing staging regression suites (`59/59` Flutter, `17/17` Storage, `17/17` Playwright, `HTTP 429` rate-limit).
- Only the 12 authenticated production smoke tests remain `BLOCKED` pending your approval of the 5-account provisioning plan above.
- **Ready to begin the Android release APK / AAB phase** immediately upon your approval.
