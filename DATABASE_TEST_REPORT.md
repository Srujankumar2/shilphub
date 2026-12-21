# ShilpHub — Staging Database Test Report

**Last Updated:** 2026-12-21  
**Staging Project:** `https://apmdfqjbyujecrvvyvco.supabase.co` (`shilphub-staging`)  
**Production Project:** `nrjjzfsuajsxcfmxddor` — **UNTOUCHED**  

---

## Historical live staging results (superseded by Phase 2 update below)

- **`staging_api_and_concurrency_tests.ps1`:** **`PASS: 40 | FAIL: 0 | SKIPPED: 0`**
- **`route_rate_limit_test.ps1` (22 parallel requests, 0 external ORS quota used):** **`PASS` (`HTTP 400: 18, HTTP 429: 4`)**

| Group | IDs | Actual Result | Status |
| :--- | :--- | :--- | :---: |
| Anon Safe & Private Columns | `6A-0`–`6A-7` | Safe `materials` `HTTP 200`; all 7 private cols/tables `HTTP 401 (42501)` | **PASS (8/8)** |
| Auth Data API & Write Blocks | `5-1`–`5-9` | Own profile, safe browse, RPCs `HTTP 200`; direct `orders` insert, `admin_assign_role`, `log_admin_event` blocked | **PASS (9/9)** |
| Auth Private Column Denials | `6B-1`–`6B-6` | All 6 exact address/coord/geo cols denied `HTTP 403 (42501)` | **PASS (6/6)** |
| Material Idempotency & Concurrency | `4A`, `4A-R`, `1`, `2` | Same UUID + single deduct, stock restore, 2 parallel orders, low-stock race (`6 x2 vs 10.000`: 1 wins, 1 rejected) | **PASS (4/4)** |
| Rental Idempotency & Overlap Race | `4B`, `3` | Duplicate rental same UUID + CEIL pricing; parallel approvals: 1 approved, 1 `Booking conflict` | **PASS (2/2)** |
| Cross-User Record Isolation | `7-1`–`7-4` | Other profiles, supplier `saved_address`, unrelated order, unrelated rental all returned `0` rows | **PASS (4/4)** |
| Chat Positive + Negative Isolation | `7-5A`, `7-5B`, `7-5` | Send `HTTP 201`; supplier `1` match, owner `1` match; outsider `0` rows | **PASS (3/3)** |
| OpenRouteService Edge Function | `RT-1`, `RT-2`, `RT-3` | Unauth `401`; valid Pune route (`5.31 km`, `5 min`, `130 pts`, `HTTP 200`); invalid coords `400` | **PASS (3/3)** |
| Account Suspension Enforcement | `SUSP-1` | Suspended user blocked from placing order (`Active authenticated account required`) | **PASS (1/1)** |
| Concurrent Fixed-Window Rate Limit | `RATE-429` | 22 parallel invalid-coord POSTs triggered `HTTP 429` (`HTTP 400: 18, HTTP 429: 4`) | **PASS (1/1)** |

---

## Previously Verified Checks

- Migrations `001`–`009` applied in `shilphub-staging` (including atomic rate limiter commit `c57e62d`): **PASS**
- PostGIS `ST_Distance` (Pune → Mumbai): **PASS (`120.14 km`)**
- `rls_results_table.sql` (`T1`–`T9`): **PASS (`9/9`)**
- Flutter suite: `dart format` (**`100 files`**), `flutter analyze` (**`0 issues`**), `flutter test` (**`41/41 PASS`**), staging web build (**`√ Built build\web`**)

---

## Environment Guardrails

- Production (`nrjjzfsuajsxcfmxddor` / `config/env.json`) was **not modified**.
- Completed migrations `001`–`009` were **not re-run**.
- Android SDK and Node.js are installed. Native device testing remains deferred.

## Phase 2 verification update (2026-12-21)

Historical Phase 2 website and Storage results: 9 categories passed, 0 failed, 1 skipped (Android SDK unavailable during Phase 2). Flutter: 54/54; analysis: 0 issues; Storage: 17/17; Playwright: 17 passed, 10 intentional skips; route burst: HTTP 400: 20, HTTP 429: 2. Live database suite passed; latest exact subtest count was not reported. Flutter and Storage were rerun separately after corrections; a clean unified rerun subsequently passed. See [PHASE_2_WEBSITE_COMPLETION_REPORT.md](PHASE_2_WEBSITE_COMPLETION_REPORT.md).

Production remains untouched during this work. Phase 1 complete; Phase 2 completed and pushed to GitHub; Phase 3 native Android; Phase 4 production deployment; Phase 5 beta launch, then stop for approval. No additional features authorized.

## Phase 3 verification update (2026-12-21)

- Android SDK installed and verified.
- Java 17, Android API 36, Build Tools 36.0.0.
- Debug and signed release APK builds passed.
- Universal, ARM64, ARM32 and x86_64 APKs verified.
- Release signing uses temporary environment variables.
- Flutter analyze: 0 issues.
- Flutter tests: 54/54 passed.
- Supabase tests: 40/40 passed.
- Storage security: 17/17 passed.
- Playwright: 17 passed, 10 intentional skips.
- Route rate limiting: PASS.
- Consolidated: 9 PASS, 0 FAIL, 1 SKIPPED.
- Native Android integration testing deferred.
- Phase 1 and Phase 2 completed.
- Phase 2 GitHub commit: 721a369.
- Phase 3 build verification completed.
- Encrypted keystore backup remains unverified.
- Phase 4 production deployment pending.
- Phase 5 beta launch is the final approved milestone.
- Production remains untouched.
