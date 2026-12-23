# ShilpHub — Continuous QA Reporting Fix Report

**Date:** 2026-12-23  
**Branch:** `fix/continuous-qa-staging-config` *(branched from `main` @ `7d0be53`)*  
**Failed Run Reference:** `51239590409` (Job `158272511802`)  
**Production Safety:** Production Supabase, Cloudflare Pages (`012cb94e`), Android `v1.0.0+1`, and live public QA dashboard remain untouched.

---

## 1. Root Cause

Two unit tests in `qa_automation/tests/test_framework_safety.py`:
- `test_staging_env_aborts_on_prod_url_override`
- `test_staging_env_aborts_on_legacy_url_override`

overrode `SHILPHUB_STAGING_URL` **without** setting a synthetic `SHILPHUB_STAGING_PUBLISHABLE_KEY`. Locally, gitignored `config/env.staging.json` supplied the key; on GitHub Actions (where `config/env.staging.json` does not exist), `load_environment()` correctly failed first with `"Staging configuration missing"` before reaching the production/legacy project-ref guard checks.

---

## 2. Changes Applied

- **`qa_automation/tests/test_framework_safety.py`:**
  1. Added synthetic `SHILPHUB_STAGING_PUBLISHABLE_KEY = "sb_publishable_test_only"` inside `test_staging_env_aborts_on_prod_url_override` and `test_staging_env_aborts_on_legacy_url_override` so both tests are 100% deterministic and independent of local config files.
  2. Added `test_staging_env_fails_safely_when_config_missing` using an isolated `tmp_path` to explicitly assert missing-config fail-safe behavior.
- **`.github/workflows/continuous-qa-reporting.yml`:** Preserved untouched (`publish_to_public` defaults to `'false'`; `QA_REPORTS_PUBLISH_TOKEN` scoped strictly to the authorized publish step only; zero `continue-on-error`).

---

## 3. Verification Results

- **Framework Safety & Sanitizer Tests:** **`14 passed in <1s`** (zero failures, zero skipped, zero reliance on local files).
- **All 7 Workflow YAMLs:** **`YAML_OK`**.
- **Sanitized Dry-Run Bundle:** Verified cleanly (`9` files incl. `.nojekyll`).

---

## 4. Next Steps (Manual Verification)

1. Open Pull Request for **`fix/continuous-qa-staging-config`** into `main`:
   `https://github.com/Srujankumar2/shilphub/pull/new/fix/continuous-qa-staging-config`
2. Trigger **ShilpHub Continuous QA Reporting** on branch **`fix/continuous-qa-staging-config`** with **`publish_to_public: false`** (dry-run).
3. Verify all 14 safety tests pass, private + sanitized artifacts upload cleanly, and no public repository push occurs.
