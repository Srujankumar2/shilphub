# ShilpHub — Android Distribution & QR Code Report

**Date:** 2026-12-22  
**Permanent Download URL:** `https://shilphub.pages.dev/download`  
**Status:** **LIVE & PUBLIC** — Release `v1.0.0` published on `https://github.com/Srujankumar2/shilphub-downloads/releases/tag/v1.0.0` (all 5 assets verified `HTTP 200`, exact SHA-256 match, `apksigner` PASS). Official download page live at `https://shilphub.pages.dev/download` (Cloudflare Pages deployment **`012cb94e`**, live Playwright **`10/10 PASS`**). Physical testing **24/24 user-confirmed PASS**. See [SHILPHUB_FINAL_PUBLIC_RELEASE_REPORT.md](file:///M:/Projects/shilphub/SHILPHUB_FINAL_PUBLIC_RELEASE_REPORT.md).

---

## 1. Permanent QR Code Assets (Generated & Verified)

All files encode the **exact** permanent URL: `https://shilphub.pages.dev/download`  
Settings: QR Version `5`, Error Correction `H` (30% recovery), Quiet Zone `4` modules, high contrast `#0F172A` on `#FFFFFF`.

| File | Format / Size | Bytes | SHA-256 |
|------|---------------|-------|---------|
| `M:\Projects\shilphub\distribution\ShilpHub_Download_QR.png` | PNG (`1440x1440`) | `9,797` | `BFB8E447827BE3CEAAB5FF6426F351B2E8477008E8ECB406B02EE78AF3FE3A8B` |
| `M:\Projects\shilphub\distribution\ShilpHub_Download_QR.svg` | Vector SVG | `10,631` | `AED6D9BC187610963E713A171261BF8CEE5276475351409BDE44F4756CE0EEE1` |
| `M:\Projects\shilphub\distribution\ShilpHub_Download_Poster.pdf` | A4 Printable PDF | `56,846` | `83685E0A20AC3618E5C34C6A8217B1C60A86BEB6209359C09B7710B9DE99693C` |
| `M:\Projects\shilphub\web\download\ShilpHub_Download_QR.png` | PNG (`600x600`, web copy) | `19,993` | `B04D2B6B4EE9F71278F43CE18D5BEFD41B1C34AD389713478DC7664F08F8F686` |
| `M:\Projects\shilphub\web\download\ShilpHub_Download_QR.svg` | Vector SVG (web copy) | `10,631` | `AED6D9BC187610963E713A171261BF8CEE5276475351409BDE44F4756CE0EEE1` |

Because the QR code points to `https://shilphub.pages.dev/download` (not directly to a versioned APK filename), **you never need to reprint or replace the QR code** when releasing future versions — simply update the APK link, version, file size, release date, and SHA-256 on the download page.

---

## 2. Official Download Page (`/download`) — Prepared Locally

- **Instant-load static mobile landing page:** `M:\Projects\shilphub\web\download\index.html`
  - Matches ShilpHub colors (`#0F172A` Navy, `#FACC15` Construction Yellow, `#F8FAFC` background).
  - Contains logo mark, app name, tagline (*Connecting Construction. Building Together.*), permanent QR code SVG, **Download Android App** button (safely disabled until approved release APK is published), version (`1.0.0+1`), minimum Android (`Android 7.0 / API 24+`), release date, SHA-256 field, 3-step installation instructions, Privacy & Support link, and **Return to Website** button (`/`).
- **In-app Flutter route:** `lib/features/download/presentation/screens/download_screen.dart` registered at `/download` and linked from `AppFooter` (`Platform → Download App`).
- **Deployment status:** **NOT deployed yet.** Existing live website (`https://shilphub.pages.dev`, deployment `cdb47526`) remains untouched.

---

## 3. Proposed Cloud APK Hosting Options (No Paid Services Required)

| Option | Cost | Pros | Cons |
|--------|------|------|------|
| **GitHub Releases (Recommended)** | **Free** | Public HTTPS direct downloads, no login required, SHA-256 checksums, version history, zero laptop dependency, no bandwidth surprises | Repository must be public (or use a dedicated public `shilphub-releases` repo if source code stays private); 2 GB per file limit |
| **Cloudflare R2** | **Free tier** (10 GB storage, zero egress fees) | Direct HTTPS custom/R2.dev URL, integrates with existing Cloudflare account, works even if GitHub repo is private | Requires creating an R2 bucket + enabling public access & optional card verification |

**Never host or publish the debug APK (`app-debug.apk`).** Only upload the signed `app-release.apk` (and optionally `app-arm64-v8a-release.apk` for smaller downloads).

---

## 4. Private Android Testing Instructions (No USB Required)

Since USB connectivity is unavailable, use either method after building `app-release.apk`:

### Option A — Google Drive (Simplest)
1. Upload `M:\Projects\shilphub\build\app\outputs\flutter-apk\app-release.apk` to your private Google Drive (keep sharing set to **Restricted / Only you**).
2. On your Android phone, open Google Drive and download `app-release.apk`.
3. Tap the downloaded APK → if prompted, allow **Install unknown apps** for Google Drive / Files.
4. Tap **Install**, open **ShilpHub**, and complete the checklist below.

### Option B — Wireless ADB (Same Wi-Fi Network)
1. On your Android phone (Android 11+): **Settings → Developer options → Wireless debugging** (enable).
2. Tap **Pair device with pairing code** and note the IP, port, and 6-digit code.
3. Run in Windows PowerShell:
   ```powershell
   M:\Android\Sdk\platform-tools\adb.exe pair <PHONE_IP>:<PAIR_PORT>
   M:\Android\Sdk\platform-tools\adb.exe connect <PHONE_IP>:<CONNECT_PORT>
   M:\Android\Sdk\platform-tools\adb.exe install -r M:\Projects\shilphub\build\app\outputs\flutter-apk\app-release.apk
   ```

---

## 5. Physical Device Testing Checklist (All Statuses: `PENDING`)

> Do **not** perform production marketplace writes without separate approval. Record actual pass/fail results below after testing.

- [ ] App launches cleanly with zero debug banner or console overlay (`PENDING`)
- [ ] Registration flow opens and validates fields (`PENDING`)
- [ ] Login / Logout / Session persistence across app restart (`PENDING`)
- [ ] **Contractor** role navigation & permissions (`PENDING`)
- [ ] **Worker** role navigation & permissions (`PENDING`)
- [ ] **Supplier** role navigation & permissions (`PENDING`)
- [ ] **Equipment Owner** role navigation & permissions (`PENDING`)
- [ ] **Super Admin** role access & non-admin denial (`PENDING`)
- [ ] **Workers** module browse/detail (`PENDING`)
- [ ] **Jobs** module browse/detail (`PENDING`)
- [ ] **Materials** module browse/detail (`PENDING`)
- [ ] **Suppliers** module browse/detail (`PENDING`)
- [ ] **Equipment** module browse/detail (`PENDING`)
- [ ] **Rentals** module authenticated view (`PENDING`)
- [ ] **Orders** module authenticated view (`PENDING`)
- [ ] **Chat** module authenticated view (`PENDING`)
- [ ] **AI Worker–Job Matching** display & explainable reasons (`PENDING`)
- [ ] **AI Material & Supplier Recommendation** display & alternatives (`PENDING`)
- [ ] Image picker selection on Android (without broad storage permission) (`PENDING`)
- [ ] Foreground location permission prompt (no background location) (`PENDING`)
- [ ] Route & distance calculation via `calculate-route` Edge Function (`PENDING`)
- [ ] Mobile navigation, responsive layout & keyboard handling (`PENDING`)
- [ ] Production Supabase connectivity (no localhost / staging dependency) (`PENDING`)

---

## 6. Gate Before Public Distribution

Before publishing the APK or deploying `/download`:
1. Complete keystore setup & build signed `app-release.apk` + `app-release.aab`.
2. Install `app-release.apk` privately on a physical Android phone and confirm the checklist above.
3. Choose APK host (GitHub Releases vs. Cloudflare R2) and explicitly approve public publishing + Cloudflare Pages deployment of `/download`.
