# ShilpHub — Automated End-to-End Test Report

**Last Updated:** 2026-12-21  
**Target Environment:** `shilphub-staging` (`https://apmdfqjbyujecrvvyvco.supabase.co`)  
**Production (`nrjjzfsuajsxcfmxddor`):** **UNTOUCHED**  
**Single Entry Command:** `powershell -ExecutionPolicy Bypass -File scripts/run_all_tests.ps1`

---

## Historical results (superseded by Phase 2 update below)

| Layer | Suite / Check | Actual Result | Status |
| :--- | :--- | :--- | :---: |
| Guardrails | Staging-only config check | Verified `apmdfqjbyujecrvvyvco` (refuses prod) | **PASS** |
| Formatting | `dart format lib test` | `100 files` formatted cleanly | **PASS** |
| Static Analysis | `flutter analyze` | **`No issues found!`** | **PASS** |
| Flutter Tests | `flutter test` | **`41/41 All tests passed!`** *(incl. 4 new role-based button/route guard tests)* | **PASS** |
| Web Build | `flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/env.staging.json` | **`√ Built build\web`** | **PASS** |
| Live Supabase API & Concurrency | `staging_api_and_concurrency_tests.ps1` | **`40/40 PASS`**, `0 FAIL`, `0 SKIPPED` | **PASS** |
| Route Rate Limiter | `route_rate_limit_test.ps1` (22 parallel reqs, 0 external ORS quota used) | **`HTTP 400: 18, HTTP 429: 4`** | **PASS** |
| Playwright Chromium E2E | `e2e/shilphub.spec.ts` (`desktop`, `tablet`, `mobile`) | Config & tests ready; **Node.js not installed on this machine** | **SKIPPED** |
| Android Integration | `flutter test integration_test` | **Android SDK not installed on this machine** | **SKIPPED** |

**Live Suite Highlights (`40/40 PASS`):**
- `6A-0`–`6A-7`: `anon` safe read (`200`), all 7 private cols/tables (`401/42501`)
- `5-1`–`5-9`: authenticated reads, RPCs (`200`), direct `orders` insert / `admin_assign_role` / `log_admin_event` blocked
- `6B-1`–`6B-6`: authenticated private address/coord/geo cols denied (`403/42501`)
- `4A`, `4A-R`, `1`, `2`: duplicate order idempotency, stock restore, 2 simultaneous orders, low-stock race (`6 x2 vs 10.000` → 1 wins, 1 rejected)
- `4B`, `3`: duplicate rental idempotency + CEIL pricing, concurrent overlapping rental approval (`1 approved, 1 conflict`)
- `7-1`–`7-4`: cross-user isolation on `profiles`, `saved_addresses`, `orders`, `rentals` (`0` rows)
- `7-5A`, `7-5B`, `7-5`: Chat positive send (`201`), both participants read (`1/1`), outsider `0` rows
- `RT-1`–`RT-3`: unauth `401`, valid HeiGIT Pune route (`5.31 km`, `5 min`, `130 pts`), invalid coords `400`
- `SUSP-1`: suspended account blocked from placing orders

**Flaky tests:** `0`

---

## Artifacts & Privacy

Excluded via `.gitignore`: `config/env.json`, `config/env.staging.json`, `config/staging_test_accounts.json`, `e2e/node_modules/`, `e2e/.auth/`, `playwright-report/`, `test-results/`, `reports/`.

---

## Historical setup instructions (Node.js and Playwright now installed)

1. **Playwright (Chromium E2E):** Install **Node.js LTS**, then run:
   ```powershell
   cd M:\Projects\shilphub\e2e
   npm install
   npx playwright install chromium
   ```
   Then re-run `powershell -ExecutionPolicy Bypass -File scripts/run_all_tests.ps1`.
2. **Android SDK:** Install **Android Studio**, run `flutter doctor --android-licenses`, connect a device or emulator, and run `flutter build apk --release --dart-define-from-file=config/env.staging.json`.

## Phase 2 verification update (2026-12-21)

Website and Storage development passed reported staging checks: 9 categories passed, 0 failed, 1 skipped (Android SDK absent). Flutter: 54/54; analysis: 0 issues; Storage: 17/17; Playwright: 17 passed, 10 intentional skips; route burst: HTTP 400: 20, HTTP 429: 2. Live database suite passed; latest exact subtest count was not reported. Flutter and Storage were rerun separately after corrections; a clean unified rerun remains pending. See [PHASE_2_WEBSITE_COMPLETION_REPORT.md](PHASE_2_WEBSITE_COMPLETION_REPORT.md).

Production remains untouched during this work. Phase 1 complete; Phase 2 documentation, final regression and GitHub publication pending; Phase 3 native Android; Phase 4 production deployment; Phase 5 beta launch, then stop for approval. No additional features authorized.
