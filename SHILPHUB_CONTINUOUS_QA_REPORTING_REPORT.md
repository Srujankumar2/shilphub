# ShilpHub — Continuous Automated QA Reporting Report

**Date:** 2026-12-23  
**Branch:** `feature/continuous-qa-reporting` *(branched from `main` @ `2b91ad2`)*  
**Assessment:** **GO (Dry-Run Ready — Live Auto-Publishing Held Pending Fine-Grained Token Setup)**

---

## 1. Architecture & Implementation Summary

- **New workflow:** `.github/workflows/continuous-qa-reporting.yml` (*ShilpHub Continuous QA Reporting*)
  - Triggers: `workflow_run` on `ShilpHub Unified E2E QA Pipeline (Optional Orchestrator)` (`types: [completed]`) + manual `workflow_dispatch` (`publish_to_public` defaults to **`'false'`** dry-run).
  - Never recursively reruns the four primary QA workflows.
  - Concurrency group (`continuous-qa-reporting-${{ github.ref }}`).
  - Least-privilege permissions: `permissions: contents: read`, `actions: read`.
  - Uses ONLY verified immutable commit SHAs (`actions/checkout@11bd7190...`, `actions/setup-python@a26af69b...`, `actions/upload-artifact@ea165f8d...`).
  - Uploads private complete reports (`continuous-qa-private-reports`) and sanitized staging bundle (`continuous-qa-sanitized-pages-bundle`) with **30-day retention**.
- **Hardened sanitizer:** `qa_automation/reporting/sanitize_for_pages.py`
  - Allowlists only 8 summary HTML/MD reports + `.nojekyll`.
  - Scrubs synthetic `eyJ...` JWT fixture strings and internal Supabase project refs (`nrjjzfsuajsxcfmxddor`, `apmdfqjbyujecrvvyvco`, `vzqwwravnqtcysnuucvl`).
  - **Fail-closed post-scrub scan** aborts publication on any secret, token, key, private account, or internal ref match.
  - Skips empty commits when sanitized report content has not changed.

---

## 2. Files Created & Modified

- `.github/workflows/continuous-qa-reporting.yml` *(new)*
- `qa_automation/reporting/sanitize_for_pages.py` *(upgraded fail-closed gate)*
- `qa_automation/reporting/consolidate_cloud_and_local.py` *(preserved & committed)*
- `qa_automation/tests/test_framework_safety.py` *(+2 sanitizer fail-closed unit tests → `13` total safety tests)*
- `SHILPHUB_FINAL_QA_AUTOMATION_REPORT.md` *(updated with live public dashboard URL)*
- `SHILPHUB_CONTINUOUS_QA_REPORTING_REPORT.md` *(this report)*

---

## 3. Manual Setup Required for Live Cross-Repository Publishing

To enable automated publishing (`publish_to_public: 'true'`) **after** reviewing dry-run artifacts:

1. Create a **fine-grained Personal Access Token** (or GitHub App installation token) scoped **ONLY** to **`Srujankumar2/shilphub-qa-reports`** with **`Contents: Read and write`** permission (no access to private `Srujankumar2/shilphub`).
2. Add it to `Srujankumar2/shilphub` under **Settings → Secrets and variables → Actions** as:
   - **`QA_REPORTS_PUBLISH_TOKEN`**
3. Keep `publish_to_public` as `'false'` for dry-run checks, and only switch to `'true'` once approved.

---

## 4. Safety, Cost & Rollback

- **Zero paid services**, **zero scheduled crons**, high-load `k6` profiles (`100`/`200`/`500` VUs) remain disabled.
- **Production website** (`https://shilphub.pages.dev`, `012cb94e`), **Android `v1.0.0+1`**, and **Supabase production** remain untouched.
- **Source repo `Srujankumar2/shilphub`** remains **`PRIVATE`**.
- **Rollback public dashboard:** revert the latest commit on `Srujankumar2/shilphub-qa-reports` `main`.
