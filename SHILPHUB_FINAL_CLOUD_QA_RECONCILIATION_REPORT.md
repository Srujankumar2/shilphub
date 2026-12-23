# ShilpHub — Final Cloud QA Reconciliation Report

**Base Commit (`main`):** `2f10284`  
**Branch:** `fix/final-cloud-qa-reconciliation`  
**Verified Dry-Run (`continuous-qa-reporting.yml`, `publish_to_public=false`):** **`51354448685`** (`SUCCESS`, `1m 37s`)  
**Previous Cloud Reporting Run:** `51353247707` (`1,133 PASS / 87 SKIP / 92.87%`)  
**Date:** 2026-12-23

---

## 1. Reconciliation Summary (Before vs. After)

| Metric | Prior Cloud (`51353247707`) | Reconciled Cloud (`51354448685`) | Delta |
|---|---:|---:|---:|
| Canonical Unique Inventory | 1,220 | **1,220** | 0 |
| Executed | 1,133 | **1,169** | **+36** |
| Passed | 1,133 | **1,169** | **+36** |
| Failed | 0 | **0** | 0 |
| Errors | 0 | **0** | 0 |
| Skipped (Approved High-Load Exclusions) | 87 | **51** | **-36** |
| Executed Pass Rate | 100.00% | **100.00%** | — |
| Execution Coverage | 92.87% | **95.82%** | **+2.95%** |

---

## 2. Exact Breakdown of the 36 Reconciled Records

1. **32 `domain_c_backend` staging API tests:** Previously skipped because `continuous-qa-reporting.yml` ran `--env=prod_readonly` instead of `--env=staging` with the already-configured staging secrets (`SHILPHUB_STAGING_URL`, `SHILPHUB_STAGING_PUBLISHABLE_KEY`, `SHILPHUB_STAGING_ACCOUNTS_JSON`). Now execute live against staging Supabase `apmdfqjbyujecrvvyvco`.
2. **3 `domain_a_mobile` release APK checks:** `test_release_apk_universal_exists_and_matches_checksum`, `test_release_apk_arm64_exists_and_matches_checksum`, and `test_release_apk_aot_targets_production_only`. Workflow now downloads the real published `v1.0.0` APKs from `Srujankumar2/shilphub-downloads` into `build/app/outputs/flutter-apk/` for read-only verification.
3. **1 `domain_d_security` web bundle check:** `test_web_release_bundle_contains_no_staging_or_secrets`. Workflow now downloads the real live bundle from `https://shilphub.pages.dev/main.dart.js` into `build/web/main.dart.js` for read-only verification.

`32 + 3 + 1 = 36` — zero fabricated passes, 100% live cloud execution evidence.

---

## 3. Additional Workflow Fixes Verified in Run `51354448685`

### A. Missing `.nojekyll` Artifact Issue Fixed
- Added `include-hidden-files: true` to the `continuous-qa-sanitized-pages-bundle` upload step in `.github/workflows/continuous-qa-reporting.yml`.
- Verified directly in downloaded artifact `reporting_51354448685/continuous-qa-sanitized-pages-bundle/`:
  - `.nojekyll` (present, 0 bytes)
  - `dashboard.html`, `execution-report.html`, `index.html`, `report.html`, `trends.html`
  - `executive-summary.md`, `requirements-traceability.md`, `summary.md`

### B. Node.js 20 Deprecation Warnings Eliminated
Upgraded `.github/workflows/continuous-qa-reporting.yml` to verified official **`node24`** immutable commit SHAs (verified via `git ls-remote` and `action.yml` `runs.using: node24`):
- `actions/checkout@d23441a48e516b6c34aea4fa41551a30e30af803` (`v6.1.0`, `node24`)
- `actions/setup-python@ece7cb06caefa5fff74198d8649806c4678c61a1` (`v6.3.0`, `node24`)
- `actions/upload-artifact@b7c566a772e6b6bfb58ed0dc250532a479d7789f` (`v6.0.0`, `node24`)
- Verified **0 Node.js 20 deprecation warnings** in run `51354448685`.

---

## 4. Safety & Exclusions

- **51 preserved exclusions:** `48` high-load approval-gated `k6` scenario tests (`baseline_100vu`, `stress_200vu`, `extended_500vu` × `16` scenarios) + `3` high-load `test_k6_profile_execution` checks remain disabled pending separate capacity and cost approval.
- **Public dashboard publishing:** Disabled (`publish_to_public=false`).
- **Production assets:** Website (`https://shilphub.pages.dev`, `012cb94e`), production Supabase (`nrjjzfsuajsxcfmxddor`), Android release `v1.0.0+1`, signing keys, and private source repo visibility remain **untouched**.
- **Secrets:** Zero credentials exposed or committed.
- **Merge status:** Pull request opened for review; **not** merged automatically.
