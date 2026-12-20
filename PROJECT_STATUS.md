# ShilpHub — Project Status

**Last Updated:** 2026-12-20  
**Tagline:** Connecting Construction. Building Together. *(formerly BuildConnect)*  
**Repository:** https://github.com/Srujankumar2/shilphub  
**Location:** `M:\Projects\shilphub`  
**Shared Platforms:** Flutter Web (primary) & Android (shared codebase; Android SDK setup pending)

---

## Completed Modules & Integrations

| Area | Status | Notes |
| :--- | :---: | :--- |
| Shared Flutter Web & Android Architecture | Complete | Adaptive `<600`, `600–1023`, `≥1024`; one shared Supabase client per environment |
| Auth, 5 Roles & Super Admin Guard | Verified on Staging | `contractor`, `worker`, `supplier`, `equipment_owner`, `super_admin` (manual SQL provisioning only) |
| Workers & Jobs (+ Applications) | Complete | Safe projections, `find_nearby_*` RPCs, worker create/edit, job post/edit/archive, shortlist/accept/reject |
| Materials, Suppliers & Equipment | Complete | Full poster warehouse/yard location capture (address, area, city, PIN, optional GPS, adjustable map pin, saved addresses) |
| Orders & Rentals | Complete | Safe `DialogRoute` + `await route.completed` lifecycle in BOTH Material & Equipment dialogs; destination coordinates passed to RPCs; atomic pricing, stock deduction/restore, GiST overlap guard |
| Realtime Chat & Saved Addresses | Complete | Verified live: message send (`HTTP 201`), both participants read (`1/1`), outsider gets `0` rows |
| Super Admin Dashboard (17 sections) | Complete | Live queries & audited RPCs with last-active-admin lock |
| Location, Maps & HeiGIT OpenRouteService | Complete | `RouteMapView` auto-invokes `calculate-route` Edge Function (`api.heigit.org`), fits bounds, draws real road polyline, zoom controls, retry, handles ORS code `2010` (`unroutable_location`) & missing coords honestly |
| Hardened `calculate-route` + Migration `009` | Ready to Deploy | POST-only, JWT + active-account check, concurrent DB rate limiting (`20261220000009_route_rate_limit.sql`), 12s timeout, safe error codes |
| Footer & Runtime Environment Text | Updated | Outdated `"UI Preview Phase"` wording replaced with accurate live `STAGING` / `PRODUCTION` indicator |
| 2 Approved AI Features (Rule-Based) | Complete | **AI Worker–Job Matching** & **AI Material & Supplier Recommendation** (explicitly explainable rule-based scoring, NOT trained ML models) |

---

## Latest Verification Results (2026-12-20)

- `dart format lib test`: **PASS** (`99 files, 0 changed`)
- `flutter pub get`: **PASS**
- `flutter analyze`: **`No issues found! (1.8s)`**
- `flutter test`: **`37/37 All tests passed!`** *(added `dialogs_and_routing_test.dart`)*
- `flutter build web --dart-define-from-file=config/env.staging.json`: **PASS (`√ Built build\web`, Wasm dry run succeeded)**
- Live `staging_api_and_concurrency_tests.ps1`: **PASS: `35` | FAIL: `1` | SKIPPED: `3`**
  - `RT-1` unauth `calculate-route` (`401`): **PASS**
  - `RT-2` live HeiGIT route (`5.31 km`, `5 min`, `130 pts`): **PASS**
  - `RT-3` invalid coords (`400`): **PASS**
  - `7-5A` / `7-5B` / `7-5` positive DM send + both participants read + outsider `0` rows: **PASS**
  - `4A` failed (`1`, `2`, `7-3` skipped) solely because staging material fixture stock is currently `0.000` (needs `staging_seed_test_fixtures.sql` reset to `10.000`).
- Android SDK (`flutter doctor -v`): **Not installed yet** — APK build not executed or claimed verified.

---

## Environment Guardrails

- **Production** (`nrjjzfsuajsxcfmxddor` in `config/env.json`): **UNTOUCHED** (zero migrations applied, not deployed).
- **Staging** (`apmdfqjbyujecrvvyvco` in `config/env.staging.json`): Migrations `001`–`008` applied; migration `009` (`20261220000009_route_rate_limit.sql`) drafted and ready for staging deployment along with the hardened `calculate-route` Edge Function.
