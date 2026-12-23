# ShilpHub — Final Automatic QA Publishing Configuration Report

**Base Commit (`main`):** `3d0945c`  
**Branch:** `fix/final-automatic-qa-publishing`  
**Public Repository:** `Srujankumar2/shilphub-qa-reports` *(untouched — no live publication performed)*  
**Current Verified Public Baseline:** Run `51366427368` (commit `05d0c232`), GitHub Pages `51366830258`  
**Date:** 2026-12-23

---

## 1. Summary of Changes

### A. Fail-Closed Publish & Provenance Gate (`qa_automation/reporting/publish_gate.py`)
- **`evaluate_publish_decision()`:**
  - Allows **automatic publication** (`mode=auto_publish`) **only** when:
    - `event_name == 'workflow_run'`
    - `repository == 'Srujankumar2/shilphub'`
    - `workflow_name == 'ShilpHub Unified E2E QA Pipeline (Optional Orchestrator)'`
    - `head_branch == 'main'`
    - `conclusion == 'success'`
    - `head_sha` is non-empty
    - `provenance_ok == True`
  - Preserves **manual `workflow_dispatch`**:
    - Default `publish_to_public='false'` → `manual_dry_run` (`allow_publish=False`)
    - Explicit `publish_to_public='true'` + `provenance_ok=True` → `manual_publish` (`allow_publish=True`)
  - Blocks all other events, untrusted branches, forks, failed/cancelled conclusions, or incomplete provenance (preserving the existing public report).
- **`validate_artifact_provenance()`:**
  - Checks latest run vs. latest successful run per primary QA workflow.
  - **Never** silently replaces a newer failed run with an older successful run (`status='blocked'`).
  - Blocks missing runs, incomplete provenance metadata, and stale artifacts (`>14` days default).
  - Explicitly classifies evidence as **`fresh`** (matches triggering SHA) vs **`historical`** (older compatible successful SHA) vs **`blocked`**.

### B. Updated Workflow (`.github/workflows/continuous-qa-reporting.yml`)
- Replaced unrestricted `--status=success --limit=1` artifact retrieval with provenance-verified selection outputting `qa_automation/reports/cloud_runs/provenance.json`.
- Added explicit `publish_gate` step invoking `qa_automation/reporting/publish_gate.py --provenance-file=qa_automation/reports/cloud_runs/provenance.json`.
- Updated the publish step condition from `inputs.publish_to_public == 'true'` to `steps.publish_gate.outputs.allow_publish == 'true'`.
- Preserved: least-privilege permissions (`contents: read`, `actions: read`), completeness gate (`min-inventory=1200`), fail-closed secret sanitization, `.nojekyll` (`include-hidden-files: true`), 30-day private artifact retention, `node24` immutable action pins, and secure `QA_REPORTS_PUBLISH_TOKEN` handling.

---

## 2. Inventory & Verification

| Check | Result |
|---|---|
| Baseline canonical inventory (preserved) | **1,220 / 1,220** (`100.00%` coverage, `0` skipped) |
| Newly added regression tests (`test_framework_safety.py`) | **+6** *(accounted separately)* |
| Total collected inventory (`pytest --collect-only`) | **1,226** |
| Framework safety & publish-gate regression tests | **26 / 26 PASSED** (`0.25s`) |
| GitHub Actions YAML validation (all 7 workflows) | **7 / 7 `YAML_OK`** |

### New Regression Tests Added (`qa_automation/tests/test_framework_safety.py`)
1. `test_publish_gate_allows_trusted_successful_main_workflow_run`
2. `test_publish_gate_blocks_failed_or_untrusted_workflow_run`
3. `test_publish_gate_manual_dry_run_default_and_explicit_publish`
4. `test_provenance_refuses_older_success_over_newer_failure`
5. `test_provenance_blocks_missing_and_stale_artifacts`
6. `test_provenance_distinguishes_fresh_vs_historical_evidence`

---

## 3. Safety Confirmation

- **No expensive workflows or high-load tests re-run** (local unit/YAML verification only).
- **No live public publication performed** (`Srujankumar2/shilphub-qa-reports` remains untouched at `05d0c232`).
- **No production changes:** website, Supabase, Android `v1.0.0+1`, signing keys, and existing app UI remain **untouched**.
- **No secrets exposed or committed.**
- **Pull request opened for human review; not merged automatically.**
