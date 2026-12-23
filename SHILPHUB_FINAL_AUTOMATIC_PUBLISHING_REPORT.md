# ShilpHub — Final Automatic QA Publishing Configuration Report

**Base Commit (`main`):** `3d0945c`  
**Branch / PR:** `fix/final-automatic-qa-publishing` (**PR #11**)  
**Latest Verified Feature-Branch Cloud Dry Run (`publish_to_public=false`):** **`51370670344`** (`SUCCESS`, `1m 38s`)  
**Prior Dry Run:** `51369028739` (`1,226 / 1,226`)  
**Public Repository:** `Srujankumar2/shilphub-qa-reports` *(untouched — no live publication performed)*  
**Date:** 2026-12-23

---

## 1. Security Corrections Implemented (`f09f6ef`)

1. **Actual triggering source repository validated:** `evaluate_publish_decision()` verifies `source_repository` (`github.event.workflow_run.repository.full_name` on `workflow_run`, `github.repository` on `workflow_dispatch`) independently of `GITHUB_REPOSITORY`.
2. **Main-branch restriction for BOTH automatic and explicit manual publishing:** `workflow_dispatch` with `publish_to_public='true'` is blocked on any branch other than `main`; feature-branch dry runs (`publish_to_public='false'`) remain permitted.
3. **Full artifact metadata & ancestry verification:** Retrieves `databaseId`, `status`, `conclusion`, `headSha`, `headBranch`, `event`, and `createdAt`. Checks commit ancestry with `git merge-base --is-ancestor` (`fetch-depth: 0`); incompatible unrelated SHAs are rejected (`blocked`) rather than blindly trusted.
4. **Exactly 4 distinct expected primary workflows required:** `validate_provenance_manifest()` rejects missing, duplicate, unexpected, malformed, or blocked records across `android-appium-e2e.yml`, `baseline-load-testing.yml`, `selenium-e2e.yml`, and `vulnerability-security-scan.yml`.
5. **Fail-closed defaults:** `provenance_ok` defaults to `False`. Rejects missing/malformed SHAs, invalid timestamps, future timestamps (`>5m` skew), stale artifacts (`>14d`), missing provenance files, and incomplete metadata.
6. **Newer failed / in-progress runs never masked:** `validate_artifact_provenance()` blocks downloading older successful runs whenever the newest run is not `status='completed'` and `conclusion='success'`.
7. **Shell expression safety & output sanitization:** Replaced direct `${{ ... }}` interpolation in shell `run:` commands with safely quoted `env:` variables. Added `sanitize_github_output_value()` to strip CR/LF and control characters before writing to `GITHUB_OUTPUT`.
8. **Final publish gate requires all checks:** Moved `publish_gate` evaluation **after** report generation, completeness, and sanitization steps (`COMPLETENESS_OK`, `REPORTS_OK`, `SANITIZATION_OK`).

---

## 2. Verified Cloud Dry-Run Results (`51370670344`)

| Metric | Value |
|---|---:|
| Baseline canonical inventory (preserved) | 1,220 |
| Publish-gate regression tests (prior PR #11 commit) | +6 |
| Additional security regression tests (`f09f6ef`) | +2 |
| **Total Consolidated Records** | **1,228** |
| **Executed / Passed** | **1,228 / 1,228** |
| **Failed / Errors / Skipped** | **0 / 0 / 0** |
| **Execution Coverage / Pass Rate** | **100.00% / 100.00%** |
| Framework safety regression suite | **28 / 28 PASSED** (`0.37s`) |
| GitHub Actions YAML validation | **7 / 7 `YAML_OK`** |
| Publish decision on feature branch | `allow_publish=false`, `mode=manual_dry_run` |
| Sanitized public bundle (`continuous-qa-sanitized-pages-bundle`) | **9 files verified** (including `.nojekyll`) |

### Verified Artifact Provenance (`provenance.json` from Run `51370670344`)
| Workflow | Status | Run ID | Branch | Commit SHA | Age |
|---|---|---:|---|---|---:|
| `android-appium-e2e.yml` | `historical` | `51343054612` | `fix/complete-qa-execution` | `d9a7262` | 0.09d |
| `baseline-load-testing.yml` | `historical` | `51360443063` | `feature/final-high-load-qa` | `802a978` | 0.03d |
| `selenium-e2e.yml` | `historical` | `51350193034` | `fix/complete-qa-execution` | `7c5f41c` | 0.07d |
| `vulnerability-security-scan.yml` | `historical` | `51321767853` | `fix/complete-qa-execution` | `f89fce1` | 0.17d |

All four records passed `git merge-base --is-ancestor` and are explicitly labeled **`historical`** (not fresh full-suite executions at `f09f6ef`).

---

## 3. Remaining Limitations & Safety

- Because GitHub's `gh run list` API does not include repository ownership directly in every JSON projection, the workflow binds `latest_ok["repository"] = TRUSTED_REPOSITORY` (the repository queried via `gh` token); full cross-repo triggering protection is independently enforced by `TRIGGER_SOURCE_REPOSITORY` (`github.event.workflow_run.repository.full_name`).
- No live public publication performed (`Srujankumar2/shilphub-qa-reports` remains untouched at `05d0c232`).
- Zero changes to production website, production Supabase, Android `v1.0.0+1`, signing keys, or existing app UI.
- PR #11 is updated and awaiting human merge approval.
