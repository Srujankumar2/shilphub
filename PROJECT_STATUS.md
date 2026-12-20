# ShilpHub — Project Status

**Last Updated:** 2026-12-20  
**Tagline:** Connecting Construction. Building Together. *(formerly BuildConnect)*  
**Location:** `M:\Projects\shilphub`  
**Shared Platforms:** Flutter Web (primary) & Android (shared codebase; Android SDK setup pending)

---

## Phase Progress

| Phase | Area | Status |
| :--- | :--- | :--- |
| 1–3 | Shared Flutter architecture, design system, 8 marketplace modules, adaptive Web/Mobile UI | Complete |
| 3b | Production Supabase client connection (`nrjjzfsuajsxcfmxddor`) | Complete (**HTTP 200**) |
| 3c | Final architecture, 5 internal roles, Super Admin UI (17 sections), protected routes | Complete |
| 3d | Location, Distance & Map Foundation | Complete |
| 4 | Unified PostgreSQL schema (16 tables), PostGIS, RLS, migrations **`001`–`008`** | Complete (**All 8 applied in `shilphub-staging`**) |
| 5 | Staging Runtime Validation (`apmdfqjbyujecrvvyvco`) | **In Progress** — Migrations `001`–`008` **PASS**, PostGIS **`120.14 km` PASS**, `rls_results_table.sql` **9/9 PASS**, `anon` Data API checks **8/8 PASS**; awaiting local `config/staging_test_accounts.json` for authenticated HTTP concurrency/isolation suite |
| 5b | Live Supabase Authentication & Super Admin (`shilphub-staging`) | **Verified on Staging** — Contractor registration, login, `profiles`, `user_roles`, and dedicated Super Admin provisioning verified by user. |
| 6 | Workers, Jobs & Job Applications | **Implemented & Verified Locally** — `SupabaseWorkerRepository` & `SupabaseJobRepository`, safe column projections, `get_marketplace_profiles()`, PostGIS `find_nearby_workers`/`find_nearby_jobs`, create/edit worker profile, post/edit/status/archive jobs, worker apply/history, contractor shortlist/accept/reject. |
| 7 | Materials, Suppliers & Equipment | **Implemented & Verified Locally** — `SupabaseMaterialRepository`, `SupabaseSupplierRepository`, `SupabaseEquipmentRepository`, safe column projections (no private `warehouse_address`/`yard_address`/exact coords), `find_nearby_materials`/`find_nearby_equipment`, stock & availability mapping. |
| 8 | Orders & Rentals | **Implemented & Verified Locally** — `SupabaseOrderRepository` (`place_material_order`, `update_order_status` with server pricing, idempotency & one-time stock restore) and `SupabaseRentalRepository` (`request_equipment_rental`, `update_rental_status` with CEIL pricing & GiST overlap guard), live Order/Rental request dialogs & **View Map** (`RouteMapSheet`). |
| 9 | Real-time Chat & Saved Addresses | **Implemented & Verified Locally** — `SupabaseChatRepository` (Realtime `messages` channel with unsubscribe cleanup, `get_or_create_direct_conversation`, `mark_conversation_read`, unread counts) and `SupabaseAddressRepository` (`saved_addresses` owner-only CRUD). |
| 10a | Super Admin Dashboard (17 sections) | **Connected to Live Supabase** — `SupabaseAdminRepository` wired to overview counts, users/roles, verification, suspensions, role grant/revoke RPCs (last-active-admin lock enforced server-side), reports moderation, audit logs, and listing tables. |
| 10b | Two Approved AI Features (Explainable Rule-Based) | **Implemented & Unit-Tested** — `ExplainableRecommendationEngine` in `lib/services/explainable_ai_services.dart`: **AI Worker–Job Matching** and **AI Material & Supplier Recommendation** (explicitly rule-based weighted scoring, NOT trained ML models). |

---

## Deployment, Routing & GitHub Preparation (2026-12-20)

- **OpenRouteService Road Routing:** `supabase/functions/calculate-route/index.ts` (server-side `OPENROUTESERVICE_API_KEY`, JWT-verified) + `lib/services/supabase_routing_service.dart` wired into `routingServiceProvider`. Falls back cleanly to straight-line distance labels when key/function is not yet deployed.
- **Website Hosting Prep:** `vercel.json` (SPA rewrite + security headers) and `web/_redirects` (Cloudflare Pages / Netlify SPA routing).
- **Android Prep:** `android/app/src/main/AndroidManifest.xml` updated with `android:label="ShilpHub"` and `INTERNET` / `ACCESS_COARSE_LOCATION` / `ACCESS_FINE_LOCATION` (no `ACCESS_BACKGROUND_LOCATION`). `flutter doctor -v` confirms Android SDK is **not installed yet**.
- **GitHub Prep:** `.gitignore` confirmed excluding `config/env.json`, `config/env.staging.json`, `config/staging_test_accounts.json`, and `DATABASE_REVIEW.zip`. Secret scan of staged files returned zero real key hits. `git add -A` completed; local `user.name`/`user.email` remain unset so user completes final commit/push.
- **Guides:** `README.md` updated and `DEPLOYMENT_GUIDE.md` created.

## Latest Verification Results (2026-12-20)

- `dart format lib test`: **PASS** (98 files, 0 changed)
- `flutter analyze`: **`No issues found! (2.0s)`**
- `flutter test`: **`33/33 All tests passed!`**
- `flutter build web --dart-define-from-file=config/env.staging.json`: **PASS (`√ Built build\web`, Wasm dry run succeeded)**
- Staging API & safe projections: **PASS (`HTTP 200` on safe endpoints; `HTTP 401/42501` on all private columns/tables/RPCs)**
- Android SDK: **Not installed on this machine** — Android build not executed or claimed verified.

---

## Environment Guardrails

- **Production** (`nrjjzfsuajsxcfmxddor` in `config/env.json`): **UNTOUCHED** (zero migrations applied, zero writes, not deployed).
- **Staging** (`apmdfqjbyujecrvvyvco` in gitignored `config/env.staging.json`): Active target for all verification.
