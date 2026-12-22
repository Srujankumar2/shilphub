# ShilpHub — Final Public Release Report

**FINAL DECISION: FULL GO — LIVE IN PRODUCTION**  
**Date:** 2026-12-22  
**Project Directory:** `M:\Projects\shilphub`  
**Source Repository (PRIVATE):** `https://github.com/Srujankumar2/shilphub` (base commit `2ba05cf3511e4e0bd22480db0e904e4e9bb1cedb`)  
**Public Distribution Repository:** `https://github.com/Srujankumar2/shilphub-downloads` (Release `v1.0.0`)  
**Official Website:** `https://shilphub.pages.dev` (Cloudflare Pages deployment **`012cb94e`** / `https://012cb94e.shilphub.pages.dev`)  
**Rollback Deployment:** `cdb47526` (`https://cdb47526.shilphub.pages.dev`)  
**Official Download Page:** `https://shilphub.pages.dev/download`  
**Production Supabase:** `nrjjzfsuajsxcfmxddor` (`APP_ENV=production`, `USE_MOCK_REPOSITORIES=false`)  
**Staging Supabase:** `apmdfqjbyujecrvvyvco` (local Supabase CLI remains linked here)

---

## 1. Executive Status

| Area | Status | Evidence |
|------|--------|----------|
| Public GitHub Release `v1.0.0` (5 assets, unauth HTTP 200) | **PASS** | `DRAFT=False`, `PRERELEASE=False`, `ASSET_COUNT=5`, zero staging APKs remain |
| Full Download & SHA-256 Match (all 4 APKs + `SHA256SUMS.txt`) | **PASS** | Every downloaded asset matched exact expected SHA-256 |
| APK Signatures (`apksigner`) on all 4 APKs | **PASS** | Cert SHA-256 `aa4f82a98849f0a38c180ab72b591740c028158843e8e22db289d88de4eb3804` |
| Production Backend Check (`libapp.so` in downloaded universal APK) | **PASS** | `nrjjzfsuajsxcfmxddor=True`; staging/legacy/`http://127.0.0.1`/`SHILPHUB_PROD_TEST=False` |
| Previously Removed Staging APKs Risk Review | **PASS (No privileged leak)** | Staging `config/env.staging.json` contains only the public `sb_publishable_` key (no `sb_secret_`, `service_role`, DB password, or test account credentials); files removed and replaced with production APKs |
| `flutter analyze` & `flutter test` | **PASS** | `0 issues` · `61/61 PASS` |
| Physical Android Testing | **PASS** | **24/24 user-confirmed PASS** |
| Cloudflare Pages Deploy (`012cb94e`) | **PASS** | Live `main.dart.js` SHA-256 `6BD0EA0086E837BCEBEC74510D9FD8A53F5D5CDD272B499D8230CAECD140642E` (`MATCHES_LOCAL=True`) |
| Live HTTP & MIME Verification | **PASS** | `/`, `/download`, `/login`, `/register`, `/admin` (`200`), QR SVG (`image/svg+xml`), QR PNG (`image/png`) |
| Live Playwright Desktop & Mobile Smoke Verification | **PASS** | **`10/10 PASS, 0 FAIL`** (`consoleErr=0`, `pageErr=0`, `stagingReqs=0`, `prodReqs=8`, `/admin` → `/admin/access-denied`, mobile `390x844` zero overflow) |
| Permanent QR Code Assets (`PNG`, `SVG`, `PDF`) | **PASS** | Encode `https://shilphub.pages.dev/download` (never version-specific APK links) |
| Hosting Costs | **\$0 / Free** | Cloudflare Pages Free + GitHub Releases Free (zero paid services enabled) |

---

## 2. Verified Public APK Download URLs (`v1.0.0+1`)

- **Release Page:** `https://github.com/Srujankumar2/shilphub-downloads/releases/tag/v1.0.0`
- **Universal (Recommended):** `https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0/ShilpHub-v1.0.0-universal.apk`
- **ARM64 (64-bit):** `https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0/ShilpHub-v1.0.0-arm64.apk`
- **ARMv7 (32-bit):** `https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0/ShilpHub-v1.0.0-armv7.apk`
- **x86_64:** `https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0/ShilpHub-v1.0.0-x86_64.apk`
- **Checksums:** `https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0/SHA256SUMS.txt`

| Asset | Size (Bytes) | Size (MB) | Verified SHA-256 (Downloaded) | Status |
|-------|--------------|-----------|-------------------------------|--------|
| `ShilpHub-v1.0.0-universal.apk` | `64,472,760` | `61.49` | `CD69EC4408C83274590494DDBE44DF93CDF0348E73D607E690B46A546B1C1326` | **MATCH** |
| `ShilpHub-v1.0.0-arm64.apk` | `25,159,982` | `23.99` | `29EDCB0FC24B2CDE4233F22616B6CB794AA1A0DC262698167B014DFE05426DF9` | **MATCH** |
| `ShilpHub-v1.0.0-armv7.apk` | `23,058,558` | `21.99` | `954EE2B4EC313E3F6C0E7B019011276A710696E2F88213E60D954548C4A65CF1` | **MATCH** |
| `ShilpHub-v1.0.0-x86_64.apk` | `26,461,270` | `25.24` | `0F59CCE44D8F3E74E5F2A55E30EDC4E495331D51F70AEBDA65963C6E0DA9DB4C` | **MATCH** |
| `SHA256SUMS.txt` | `373` | `<0.01` | `AE5584D96971B9A2AD1280C2722F2AB72C1F8A75B579132DFB8FF7D330C17A87` | **HTTP 200** |

**Signing Certificate:** `CN=ShilpHub, OU=Engineering, O=ShilpHub, L=Bengaluru, ST=Karnataka, C=IN`  
**Certificate SHA-256:** `aa4f82a98849f0a38c180ab72b591740c028158843e8e22db289d88de4eb3804`  
**Application ID:** `com.shilphub.shilphub` · **Version:** `1.0.0+1` · **minSdk:** `24` (Android 7.0) · **targetSdk:** `36` (Android 16)

---

## 3. Permanent QR Code File Locations

All assets encode `https://shilphub.pages.dev/download` (QR v5, ECC-H 30%, 4-module quiet zone):
- `M:\Projects\shilphub\distribution\ShilpHub_Download_QR.png` (`1440x1440`, `9,797` B)
- `M:\Projects\shilphub\distribution\ShilpHub_Download_QR.svg` (`10,631` B)
- `M:\Projects\shilphub\distribution\ShilpHub_Download_Poster.pdf` (`56,846` B, printable A4 poster)

---

## 4. Security & Compliance Notes

- **OpenStreetMap attribution:** Visible `© OpenStreetMap contributors` attribution is present in `lib/core/widgets/route_map_sheet.dart:411`. Minor future cleanup: align `userAgentPackageName` from `'com.shilphub.app'` to `'com.shilphub.shilphub'` in the next release (deferred to keep tested v1.0.0 APKs untouched).
- **AAB `jarsigner` warnings:** `jar verified.` — ZIP entry order warnings from `JarInputStream` and self-signed / no-timestamp notices are standard for AGP `.aab` builds; AAB is **not** published to Google Play.
- **Git & credentials:** Source repo `Srujankumar2/shilphub` remains **private**. Signing keys, `android/key.properties`, `config/env*.json`, and test account files remain strictly outside Git.

---

## 5. Rollback & Future Update Instructions

- **Rollback Website:** Cloudflare Dashboard → **Workers & Pages → shilphub → Deployments → `cdb47526` → Rollback to this deployment**.
- **Future App Updates:**
  1. Bump `version:` in `pubspec.yaml` (e.g., `1.1.0+2`).
  2. Run `M:\Backups\ShilpHub\build_android_release.ps1` (reusing the same release keystore).
  3. Upload the new APKs + `SHA256SUMS.txt` to a new tag (e.g., `v1.1.0`) in `Srujankumar2/shilphub-downloads`.
  4. Update version, size, checksums, and release links in `web/download/index.html` and `download_screen.dart`, rebuild `build/web`, and redeploy to Cloudflare Pages. **The permanent QR code never needs to change.**

---

## 6. Remaining Limitations

- App is distributed via direct signed APK download (sideloaded — users allow *Install unknown apps* once) rather than Google Play Store.
- One additional physical install test via the public QR code → `/download` link is recommended for user-side final sanity check (not claimed as performed by automation).
- Supabase production Free Plan has no scheduled backups; keep periodic manual backups in `M:\Backups\ShilpHub\`.
