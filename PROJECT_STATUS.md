# ShilpHub — Project Status

**Last Updated:** 2026-12-21  
**Tagline:** Connecting Construction. Building Together. *(formerly BuildConnect)*  
**Repository:** https://github.com/Srujankumar2/shilphub  
**Location:** `M:\Projects\shilphub`  
**Shared Platforms:** Flutter Web (primary) & Android (shared codebase; Android SDK setup pending)

---

## Completed Modules & Automated Verification

| Area | Status | Notes |
| :--- | :---: | :--- |
| Shared Flutter Web & Android Architecture | Complete | Adaptive `<600`, `600–1023`, `≥1024`; single shared Supabase client per environment |
| Auth, 5 Roles & Posting Route Guards | Verified | Role-based buttons + direct route redirects on `/materials/post`, `/equipment/post`, `/jobs/post`, `/admin*` |
| Workers, Jobs (+ Applications), Materials, Suppliers, Equipment | Complete | Safe projections, `find_nearby_*` RPCs, full warehouse/yard location capture, live explainable rule-based AI notices |
| Orders, Rentals, Realtime Chat & Saved Addresses | Verified Live | **PASS** on staging including concurrency, idempotency, stock restore, chat participant positive+outsider negative |
| Super Admin Dashboard (17 sections) | Complete | Live queries & audited RPCs with last-active-admin lock |
| OpenRouteService (`api.heigit.org`) & Rate Limiter | Verified Live | Migration `009` + commit `c57e62d` preserved; **`RT-1..RT-3 PASS` + `RATE-429 PASS` (`HTTP 400: 20, HTTP 429: 2`)** |
| Unified Test Runner | Complete | `scripts/run_all_tests.ps1` + Playwright suite ready (`e2e/`, `e2e/playwright.config.ts`) |
| 2 Approved AI Features (Rule-Based) | Wired in UI | `ExplainableRecommendationEngine` wired into materials and jobs listing/detail screens (explicitly NOT trained ML models) |

---

## Latest Verification Results (2026-12-21)

- `flutter analyze`: **`No issues found!`**
- `flutter test`: **`54/54 All tests passed!`**
- `flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/env.staging.json`: **PASS (`√ Built build\web`)**
- Live Supabase Suite (`staging_api_and_concurrency_tests.ps1`): **PASS (latest count not reported)**
- Concurrent Route Rate-Limit Burst (`route_rate_limit_test.ps1`): **`PASS` (`HTTP 400: 20, HTTP 429: 2`)**
- Playwright Chromium E2E: **PASS** (17 passed, 10 intentional skips)
- Android Tests / APK Build: **SKIPPED** (Android SDK not installed yet)

See [AUTOMATED_TEST_REPORT.md](AUTOMATED_TEST_REPORT.md) and [DATABASE_TEST_REPORT.md](DATABASE_TEST_REPORT.md).

---

## Environment Guardrails

- **Production** (`nrjjzfsuajsxcfmxddor` in `config/env.json`): **UNTOUCHED**.
- **Staging** (`apmdfqjbyujecrvvyvco` in `config/env.staging.json`): Migrations `001`–`011` applied on staging; migration history reconciliation pending.

## Phase 2 verification update (2026-12-21)

Website and Storage development passed reported staging checks: 9 categories passed, 0 failed, 1 skipped (Android SDK absent). Flutter: 54/54; analysis: 0 issues; Storage: 17/17; Playwright: 17 passed, 10 intentional skips; route burst: HTTP 400: 20, HTTP 429: 2. Live database suite passed; latest exact subtest count was not reported. Flutter and Storage were rerun separately after corrections; a clean unified rerun remains pending. See [PHASE_2_WEBSITE_COMPLETION_REPORT.md](PHASE_2_WEBSITE_COMPLETION_REPORT.md).

Production remains untouched during this work. Phase 1 complete; Phase 2 documentation, final regression and GitHub publication pending; Phase 3 native Android; Phase 4 production deployment; Phase 5 beta launch, then stop for approval. No additional features authorized.
