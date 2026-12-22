# ShilpHub — QA Runtime Stability Fix Report

**Date:** 2026-12-22  
**Branch:** `fix/qa-runtime-stability` *(branched from `main` @ `d4e2c26`)*  
**Production Safety:** Production Supabase (`nrjjzfsuajsxcfmxddor`), Cloudflare Pages (`012cb94e`), and Android `v1.0.0+1` remain completely untouched.

---

## 1. Root Causes & Fixes

### Task 1 — Android Appium Runner Disk Exhaustion (Run `51127554526`)
- **Error:** `Post Setup Flutter stable` → `zstd: error 70: Write error: cannot write block: No space left on device`.
- **Root cause:** `subosito/flutter-action` ran with `cache: true`, compressing the entire Flutter SDK + pub cache during post-job cleanup after APK build files filled the `ubuntu-latest` disk.
- **Fixes applied in `.github/workflows/android-appium-e2e.yml`:**
  1. Disabled Flutter SDK caching (`cache: false`).
  2. Added safe pre-setup cleanup removing unused `.NET`, `ndk`, `ghc`, `boost`, and `CodeQL` (~20+ GB freed while keeping Android SDK, Java 17, Flutter, Node, Python, KVM, ADB, and emulator intact).
  3. Added `df -h /` diagnostics before cleanup, after cleanup, after Flutter setup, after APK build, and at final cleanup.
  4. Added `if: always()` graceful shutdown for emulator (`adb emu kill`) and Appium (`pkill -f "appium"`).
  5. **Zero** `continue-on-error` flags added.

### Task 2 — k6 Threshold Breach (Run `51128040877`)
- **Observed run metrics:** `2` max VUs, `20` completed iterations (`0` interrupted), avg iteration `1.53s`, P95 iteration `1.73s`, total `25.7s`, exit code `99`.
- **HTTP vs Iteration math:** `shilphub_smoke.js` calls `sleep(1)` per iteration, so actual HTTP duration is **~530 ms avg / ~730 ms P95** — breaching `p(50)<500` by ~30 ms while comfortably passing `p(95)<1500` and `p(99)<3000`.
- **Measured local staging baseline (5 read-only samples to `apmdfqjbyujecrvvyvco` in `eu-west-1`):**
  - Sample 1 (cold): `2,162.8 ms` (`dns=24ms tcp=55ms tls=159ms ttfb=2,163ms`) — HTTP 200
  - Sample 2 (warm): `348.8 ms` — HTTP 200
  - Sample 3 (warm): `397.6 ms` — HTTP 200
  - Sample 4 (jitter): `1,194.1 ms` — HTTP 200
  - Sample 5 (warm): `441.0 ms` — HTTP 200
- **Fixes applied in `.github/workflows/baseline-load-testing.yml`:**
  1. Captured `k6` exit code (`id: k6_run`) so Python Domain E checks, Step Summary HTTP metrics (`avg`/`med`/`p90`/`p95`/`max`/`fail rate`), and 30-day artifact upload **always execute even when k6 exits 99**.
  2. Propagated the exact k6 exit code in a final step so threshold breaches **still fail the workflow honestly** (never hidden).
  3. **Threshold NOT silently altered** — proposed for your explicit approval below:
     - Keep `http_req_failed: rate<0.02`, `p(95)<1500`, `p(99)<3000`.
     - Propose changing **`p(50)<500` → `p(50)<800`** for cross-region GitHub US runner → Supabase `eu-west-1` staging Free Tier RTT + cold-start jitter.

---

## 2. Files Changed

- `.github/workflows/android-appium-e2e.yml`
- `.github/workflows/baseline-load-testing.yml`
- `SHILPHUB_QA_RUNTIME_FIX_REPORT.md`

Working workflows `selenium-e2e.yml`, `vulnerability-security-scan.yml`, `unified-e2e-pipeline.yml`, and `main.yml` were **not modified**.

---

## 3. Validation & Safety Verification

- **All 6 workflow YAMLs:** Validated with `PyYAML` (all `workflow_dispatch`, zero unintended Cloudflare deploy triggers).
- **Framework safety tests (`-m framework`):** Verified locally.
- **Test counts preserved:** `1,211` collected (`300 × 4` workflows + `11` framework safety guards).
- **High-load profiles (`100` / `200` / `500` VUs):** Disabled without explicit approval.
- **GitHub CLI:** Not installed locally (`gh` absent); run both smoke checks manually from **GitHub → Actions** on branch **`fix/qa-runtime-stability`**.
