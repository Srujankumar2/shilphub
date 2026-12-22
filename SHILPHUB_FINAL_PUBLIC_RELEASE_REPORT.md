# ShilpHub — Final Public Release Report

**Date:** 2026-12-22  
**Project Directory:** `M:\Projects\shilphub`  
**Live Website (Production, intact rollback target):** `https://shilphub.pages.dev` (Cloudflare Pages deployment `cdb47526`)  
**Official Download Page (Prepared & Built Locally):** `https://shilphub.pages.dev/download` *(awaiting `shilphub-downloads` repo creation before deploying so zero links 404)*  
**Production Supabase:** `nrjjzfsuajsxcfmxddor` (`APP_ENV=production`, `USE_MOCK_REPOSITORIES=false`)  
**Staging Supabase:** `apmdfqjbyujecrvvyvco` (local Supabase CLI remains linked here)

---

## 1. Executive Status

| Area | Status | Notes |
|------|--------|-------|
| Signed Release APKs (4 variants) | **PASS** | Verified with `apksigner`, `aapt`, SHA-256, and AOT `libapp.so` scan |
| Signed Release AAB | **PASS** | Verified with `jarsigner -verify` (not published to Google Play) |
| Physical Android Testing | **PASS** | **24/24 user-confirmed PASS** (all 5 roles, 8 modules, 2 AI features, uploads, location/routing) |
| `flutter analyze` | **PASS** | `0 issues` |
| `flutter test` | **PASS** | `61/61 PASS` |
| Production Flutter Web Build (`build/web`) | **PASS** | `main.dart.js` SHA-256 `6BD0EA0086E837BCEBEC74510D9FD8A53F5D5CDD272B499D8230CAECD140642E` |
| Permanent QR Code Assets (`PNG`, `SVG`, `PDF`) | **PASS** | Encode exact permanent URL `https://shilphub.pages.dev/download` |
| Cloud APK Hosting (`shilphub-downloads` public repo) | **BLOCKED (Manual Action)** | Source repo `Srujankumar2/shilphub` is **PRIVATE** (HTTP 404 unauth); `gh` CLI not installed; Cloudflare R2 not enabled (`code: 10042`). Assets staged in `M:\Backups\ShilpHub\release_v1.0.0\`. |
| Cloudflare Pages Deploy of `/download` | **PENDING** | Intentionally held until `shilphub-downloads` Release `v1.0.0` is live so public links never 404. |
| Hosting Cost | **\$0 / Free** | Cloudflare Pages Free + GitHub Releases Free |

---

## 2. Verified Signed Release Artifacts (`v1.0.0+1`)

All artifacts signed by:
- **Certificate DN:** `CN=ShilpHub, OU=Engineering, O=ShilpHub, L=Bengaluru, ST=Karnataka, C=IN`
- **Certificate SHA-256:** `aa4f82a98849f0a38c180ab72b591740c028158843e8e22db289d88de4eb3804`
- **Application ID:** `com.shilphub.shilphub` · **minSdk:** `24` (Android 7.0) · **targetSdk:** `36` (Android 16)

| Release Asset Name (Staged) | Size (Bytes) | Size (MB) | SHA-256 | Verification |
|-----------------------------|--------------|-----------|---------|--------------|
| `ShilpHub-v1.0.0-universal.apk` | `64,472,760` | `61.49` | `CD69EC4408C83274590494DDBE44DF93CDF0348E73D607E690B46A546B1C1326` | **EXACT MATCH** + `apksigner` PASS |
| `ShilpHub-v1.0.0-arm64.apk` | `25,159,982` | `23.99` | `29EDCB0FC24B2CDE4233F22616B6CB794AA1A0DC262698167B014DFE05426DF9` | **EXACT MATCH** + `apksigner` PASS |
| `ShilpHub-v1.0.0-armv7.apk` | `23,058,558` | `21.99` | `954EE2B4EC313E3F6C0E7B019011276A710696E2F88213E60D954548C4A65CF1` | `apksigner` PASS |
| `ShilpHub-v1.0.0-x86_64.apk` | `26,461,270` | `25.24` | `0F59CCE44D8F3E74E5F2A55E30EDC4E495331D51F70AEBDA65963C6E0DA9DB4C` | `apksigner` PASS |
| `app-release.aab` *(not published)* | `62,102,399` | `59.23` | `5360D7E055CC2C258AF11D083EF4D666AE1C1FFB1F7E9EE407F0200E12FF9ABB` | `jarsigner` verified |

**Staged upload folder (outside Git):** `M:\Backups\ShilpHub\release_v1.0.0\` (contains all 4 renamed APKs + `SHA256SUMS.txt` + `RELEASE_NOTES_v1.0.0.md`).

### Security Verification (`libapp.so` & Web Bundle)
- **Universal Release APK (`libapp.so`):** `nrjjzfsuajsxcfmxddor` = **True**; staging = **False**; legacy = **False**; `http://127.0.0.1` = **False**; `SHILPHUB_PROD_TEST` = **False**.
- **Production Web Bundle (`build/web/main.dart.js`):** `nrjjzfsuajsxcfmxddor` = **True**; staging = **False**; legacy = **False**; `http://127.0.0.1` = **False**; `DEMO DATA` = **False**.
- **Git exclusions verified:** `android/key.properties`, `config/env.json`, `config/prod_test_accounts.json`, `config/staging_test_accounts.json` are all ignored.

---

## 3. Target Public APK Download URLs

Once you create the **public** GitHub repository **`Srujankumar2/shilphub-downloads`** (keeping private source repo **`Srujankumar2/shilphub`** untouched!) and publish Release **`v1.0.0`** with the 4 APKs from `M:\Backups\ShilpHub\release_v1.0.0\`, these exact links wired into `/download` will immediately serve unauthenticated HTTPS downloads:

- Universal (Recommended): `https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0/ShilpHub-v1.0.0-universal.apk`
- ARM64: `https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0/ShilpHub-v1.0.0-arm64.apk`
- ARMv7: `https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0/ShilpHub-v1.0.0-armv7.apk`
- x86_64: `https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0/ShilpHub-v1.0.0-x86_64.apk`
- Release Page: `https://github.com/Srujankumar2/shilphub-downloads/releases/tag/v1.0.0`

---

## 4. Permanent QR Code Assets

All assets encode `https://shilphub.pages.dev/download` (QR v5, ECC-H 30%, 4-module quiet zone):
- `M:\Projects\shilphub\distribution\ShilpHub_Download_QR.png` (`1440x1440`, `9,797` B)
- `M:\Projects\shilphub\distribution\ShilpHub_Download_QR.svg` (`10,631` B)
- `M:\Projects\shilphub\distribution\ShilpHub_Download_Poster.pdf` (`56,846` B, A4 printable)

---

## 5. Minor Non-Blocking Notes / Warnings

1. **AAB `jarsigner` warnings:** `jar verified.` — the `JarInputStream` warnings on AGP-generated `.aab` files are standard JDK behavior due to ZIP entry ordering (`META-INF/` placed after bundle entries), and the self-signed / no-timestamp warnings are standard for Android app signing keys (valid until `2054-05-09`). `apksigner` verified all 4 APKs cleanly.
2. **OpenStreetMap attribution:** Visible `© OpenStreetMap contributors` attribution is present in `route_map_sheet.dart:411`. Minor future cleanup: update `userAgentPackageName` from `'com.shilphub.app'` to `'com.shilphub.shilphub'` in the next release (deferred here to preserve the already-tested APKs).
3. **Cloudflare Pages 25 MiB per-file limit:** Only `arm64` (`23.99` MB) and `armv7` (`21.99` MB) fit on Cloudflare Pages directly; `universal` (`61.49` MB) and `x86_64` (`25.24` MB) require GitHub Releases (`shilphub-downloads`) or Cloudflare R2.

---

## 6. Two-Step Go-Live & Rollback Instructions

### Go Live (2 minutes)
1. Create a **new Public** repository named **`shilphub-downloads`** at `https://github.com/new` under `Srujankumar2` (keep `shilphub` **Private**!).
2. Create Release tag **`v1.0.0`**, paste `M:\Backups\ShilpHub\release_v1.0.0\RELEASE_NOTES_v1.0.0.md`, and upload all 4 APKs + `SHA256SUMS.txt` from `M:\Backups\ShilpHub\release_v1.0.0\`.
3. Deploy the already-built & verified `build/web` to Cloudflare Pages:
   ```powershell
   npx.cmd wrangler pages deploy "M:\Projects\shilphub\build\web" --project-name shilphub --branch main
   ```

### Rollback
If any issue occurs after deploying `/download`, roll back immediately in Cloudflare Dashboard → **Workers & Pages → shilphub → Deployments → `cdb47526` → Rollback to this deployment**.

### Future App Updates
1. Bump `version:` in `pubspec.yaml` (e.g., `1.1.0+2`).
2. Run `M:\Backups\ShilpHub\build_android_release.ps1` (reusing the same keystore!).
3. Upload the new APKs to a new GitHub Release tag (e.g., `v1.1.0`) in `shilphub-downloads`.
4. Update the version, size, checksums, and URLs in `web/download/index.html` and `download_screen.dart`, rebuild, and redeploy `build/web`. **The permanent QR code never needs to change.**
