# ShilpHub — GitHub Actions CI Repair Report

**Date:** 2026-12-22  
**Branch:** `fix/qa-ci-execution` *(branched from `fix/qa-action-references`, preserving `main`, `qa/enterprise-automation`, and backup branches)*  
**Production Safety:** Production Supabase (`nrjjzfsuajsxcfmxddor`), Cloudflare Pages (`012cb94e`), and Android release (`v1.0.0+1`) untouched.

---

## 1. Original Cloud Failures & Verified Root Causes

| Workflow | Run ID | Original Error | Confirmed Root Cause | Fix Applied |
|----------|--------|----------------|----------------------|-------------|
| **Selenium End-to-End Test Suite** | `51117837706` | `Unable to resolve action subosito/flutter-action@2d3d18d7...` | Invalid pinned commit SHA | Replaced with verified `v2.18.0` SHA `f2c4f6686ca8e8d6e6d0f28410eeef506ed66aff` (`git ls-remote`) |
| **Android Appium E2E Automation** | `51118595340` | Unable to resolve `reactivecircus/android-emulator-runner@d007f4a0...` & `subosito/flutter-action@2d3d18d7...` | Invalid pinned commit SHAs (also invalid `actions/setup-java@c5195efe...`) | Replaced with verified `v2.34.0^{}` `1dcd0090116d15e7c562f8db72807de5e036a4ed`, `v2.18.0` `f2c4f6686ca8e8d6e6d0f28410eeef506ed66aff`, and `v4.7.0` `3a4f6e1af504cf6a31855fa899c6aa5355ba6c12` |
| **Baseline Load Testing** | `51118648321` | `NO_PUBKEY C780D0BDB1A69C86` / `Unsupported filetype in k6-archive-keyring.gpg` | Broken/rotated apt GPG keyring import from `keyserver.ubuntu.com` | Replaced apt install with official verified **`grafana/setup-k6-action@c47136d33d365efbeb9ae7266908b5dcf98cdece # v1.3.0`** + `k6 version` verification |
| **Vulnerability & Security Scan** | `51119422623` | `aquasecurity/trivy info found version: 0.58.1 ... exit code 1` | **`trivy` `v0.58.1` release assets return HTTP 404** (`trivy_0.58.1_Linux-64bit.tar.gz` & `checksums.txt` both 404) | Upgraded to live HTTP 200 **`trivy v0.77.0`**, separated Gitleaks/Trivy/Semgrep into independent steps with **`sha256sum -c`** checksum verification, and gated Semgrep/Trivy to `mode == 'full'` |

---

## 2. Verified External Action References (`git ls-remote`)

| Action | Tag | Old SHA | Verified SHA |
|--------|-----|---------|--------------|
| `subosito/flutter-action` | `v2.18.0` | `2d3d18d7f63a84f3971a134572496911e61a4475` | `f2c4f6686ca8e8d6e6d0f28410eeef506ed66aff` |
| `actions/setup-java` | `v4.7.0` | `c5195efecf7bdfc987ee8bae7a71cb8b11521c00` | `3a4f6e1af504cf6a31855fa899c6aa5355ba6c12` |
| `reactivecircus/android-emulator-runner` | `v2.34.0` | `d007f4a07f85b812708f6d2c15b384724e6bb57e` | `1dcd0090116d15e7c562f8db72807de5e036a4ed` |
| `grafana/setup-k6-action` | `v1.3.0` | *(apt keyring)* | `c47136d33d365efbeb9ae7266908b5dcf98cdece` |
| `actions/checkout` | `v4.2.2` | `11bd71901bbe5b1630ceea73d27597364c9af683` | `11bd71901bbe5b1630ceea73d27597364c9af683` (unchanged) |
| `actions/setup-python` | `v5.6.0` | `a26af69be951a213d495a4c3e4e4022e16d87065` | `a26af69be951a213d495a4c3e4e4022e16d87065` (unchanged) |
| `actions/setup-node` | `v4.4.0` | `49933ea5288caeca8642d1e84afbd3f7d6820020` | `49933ea5288caeca8642d1e84afbd3f7d6820020` (unchanged) |
| `actions/upload-artifact` | `v4.6.2` | `ea165f8d65b6e75b540449e92b4886f43607fa02` | `ea165f8d65b6e75b540449e92b4886f43607fa02` (unchanged) |

---

## 3. Verified Binary Release URLs (HTTP 200)

- `gitleaks v8.21.2`: `gitleaks_8.21.2_linux_x64.tar.gz` + `gitleaks_8.21.2_checksums.txt` (`200 OK`)
- `trivy v0.77.0`: `trivy_0.77.0_Linux-64bit.tar.gz` + `trivy_0.77.0_checksums.txt` (`200 OK`)
- `k6`: installed via official `grafana/setup-k6-action@v1.3.0`

---

## 4. Test Coverage Preserved

- **Total Collected:** **`1,211`** (`300` Android Appium + `300` Baseline Load Testing + `300` Selenium E2E + `300` Vulnerability & Security + `11` Framework Safety Guards)
- **All 6 workflows:** `YAML_OK`, manual `workflow_dispatch` only, zero unintended Cloudflare deployment triggers, 30-day private artifact retention.
- **`main.yml`:** Preserved completely untouched.

---

## 5. Cloud Dispatch Blocker & Manual Next Steps

- **`gh` CLI is not installed** on this Windows laptop, so workflows cannot be dispatched programmatically from this session.
- After opening and reviewing the PR for `fix/qa-ci-execution`:
  1. Go to **GitHub → Actions** and run each of the four workflows in **`smoke`** mode on branch **`fix/qa-ci-execution`** sequentially.
  2. Confirm all four pass before merging into `main`.
  3. High-load `k6` profiles (`100` / `200` / `500` VUs) remain disabled without explicit approval.
