# ShilpHub — Global QA Workflow Execution Correction Report

**Date:** 2026-12-23  
**Branch:** `fix/complete-qa-execution` *(branched from `main` @ `90f341b`)*  
**Production Safety:** Production Supabase, Cloudflare Pages (`012cb94e`), Android `v1.0.0+1`, and live public QA dashboard remain **completely untouched**.

---

## 1. Root Causes Identified in Global `pytest.skip` Audit

Across `qa_automation/tests/`:
1. **Unconditional trailing `pytest.skip(...)` even when tools were installed:**
   - `domain_d_security`: `semgrep`, `gitleaks`, `trivy` always skipped even on CI where they were installed.
   - `domain_e_perf`: `k6` scenarios always skipped even on CI where `k6` was installed (separate from the legitimate high-load `100`/`200`/`500` VU approval skips).
   - `domain_a_mobile`: Appium tests unconditionally skip without an active `SHILPHUB_APPIUM_URL` session.
   - `domain_b_web`: Selenium matrix tests unconditionally skip after `importorskip("selenium")`.
2. **Missing execution coverage gate:** `run_all_tests.py` returned exit code `0` even when most tests in a suite were skipped.

---

## 2. Corrections Applied

- **`qa_automation/run_all_tests.py`:**
  - Added explicit `--mode smoke|full` CLI flag.
  - Added **`--min-coverage <pct>`** execution coverage gate (exits code **`2`** when `execution_coverage_pct < min_coverage`).
- **`qa_automation/tests/domain_d_security/test_security_audit.py`:**
  - Removed unconditional skip from `test_external_security_scanners_availability`; now actually executes `<tool> version/--version` and asserts exit code `0` when installed.
- **`qa_automation/tests/domain_e_perf/test_performance_smoke.py`:**
  - Removed unconditional skip; actually runs **`k6 inspect shilphub_smoke.js`** when `k6` is installed while preserving high-load `100`/`200`/`500` VU approval skips.
- **`qa_automation/tests/domain_e_perf/test_perf_scenario_matrix.py` & `test_perf_expansion.py`:**
  - Removed unconditional trailing skips; verifies k6 script presence, staging guard (`apmdfqjbyujecrvvyvco`), and threshold definitions when `k6` is installed while keeping high-load profiles safely skipped.
- **`.github/workflows/baseline-load-testing.yml`:** Added `--mode="${{ inputs.mode }}" --min-coverage=60`.
- **`.github/workflows/vulnerability-security-scan.yml`:** Added `--mode=full --min-coverage=50` for full mode.

---

## 3. Remaining Honest Blockers (Not Masked)

- **Authenticated staging CI tests (`domain_c_backend` & `domain_d_security`):** Require optional repository secret **`SHILPHUB_STAGING_ACCOUNTS_JSON`** on GitHub-hosted runners.
- **Appium live mobile UI execution (`domain_a_mobile`):** Requires active emulator/physical device session in `mode=full`.
- **Selenium full DOM interaction matrix (`domain_b_web`):** Requires active Flutter Web semantics locator execution against runner-hosted staging build (`http://127.0.0.1:4173`).
- **High-load `k6` profiles (`100` / `200` / `500` VUs):** Intentionally preserved as safety skips until explicitly approved.

---

## 4. Verification Results

- **All 7 workflow YAMLs:** **`YAML_OK`**.
- **Framework safety & completeness-gate tests:** **`18 / 18 PASS`**.
- **Total test inventory preserved:** **`1,218`** (`300 × 4` workflows + `18` framework safety/gate tests).
