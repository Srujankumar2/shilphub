# ShilpHub — CI Execution Investigation & Verification Report

**Date:** 2026-12-22  
**Repository:** `Srujankumar2/shilphub`  
**`origin/main`:** `dbae795` *(still contains old unfixed workflow configurations)*  
**`origin/fix/qa-ci-execution`:** `5304844` *(contains ALL verified repairs — `0` broken references)*  
**Merge Readiness:** **Awaiting cloud smoke runs executed on branch `fix/qa-ci-execution`**

---

## 1. Confirmed Root Cause of All Four Failed Runs

| Workflow | Run ID | Exact Failure Seen | Why It Happened |
|----------|--------|--------------------|-----------------|
| **Android Appium E2E Automation** | `51120992291` | Invalid `android-emulator-runner` & `flutter-action` SHAs | **Executed `origin/main` (`dbae795`)**, not `fix/qa-ci-execution` (`5304844`) |
| **Baseline Load Testing** | `51121251485` | `k6-archive-keyring.gpg` / `NO_PUBKEY C780D0BDB1A69C86` / exit 100 | **Executed `origin/main` (`dbae795`)**, not `fix/qa-ci-execution` (`5304844`) |
| **Selenium End-to-End Test Suite** | `51121541970` | Invalid `subosito/flutter-action` SHA | **Executed `origin/main` (`dbae795`)**, not `fix/qa-ci-execution` (`5304844`) |
| **Vulnerability & Security Scan** | `51121846276` | Trivy `v0.58.1` exit code 1 | **Executed `origin/main` (`dbae795`)**, not `fix/qa-ci-execution` (`5304844`) |

### Direct Git Proof
- On `origin/main` (`dbae795`), all 4 broken lines are still present verbatim (`k6-archive-keyring.gpg`, `v0.58.1`, `2d3d18d7f63a84f3971a134572496911e61a4475`, `d007f4a07f85b812708f6d2c15b384724e6bb57e`).
- On `origin/fix/qa-ci-execution` (`5304844`), **`ORIGIN_FIX_BROKEN_REF_HITS=0`**.
- Therefore, **no redundant rewrite of the corrected workflow files was performed**.

---

## 2. Cloud Dispatch Blocker

- **`gh` (GitHub CLI) is NOT installed** on this Windows laptop, so this session cannot call `gh workflow run --ref fix/qa-ci-execution` or inspect live run logs directly.

---

## 3. Exact Manual Steps to Run the Fixed Workflows

For **each** of the four workflows in **GitHub → Actions**:

1. Click the workflow name in the left sidebar:
   - **Android Appium E2E Automation**
   - **Baseline Load Testing**
   - **Selenium End-to-End Test Suite**
   - **Vulnerability & Security Scan**
2. Click **Run workflow**.
3. **CRITICAL:** Change the **Use workflow from** dropdown from **`Branch: main`** to **`Branch: fix/qa-ci-execution`**.
4. Keep mode set to **`smoke`**.
5. Click the green **Run workflow** button.
6. Confirm each run completes cleanly and uploads its 30-day report artifact before merging the PR into `main`:
   - PR URL: `https://github.com/Srujankumar2/shilphub/pull/new/fix/qa-ci-execution`

---

## 4. Safety & Requirements Preserved

- **Test Counts:** `1,211` total (`300 × 4` workflows + `11` framework safety guards).
- **`main.yml`:** Preserved untouched.
- **High-load `k6` profiles (`100` / `200` / `500` VUs):** Disabled without explicit approval.
- **Production:** Supabase (`nrjjzfsuajsxcfmxddor`), Cloudflare Pages (`012cb94e`), website design, and Android `v1.0.0+1` completely untouched.
