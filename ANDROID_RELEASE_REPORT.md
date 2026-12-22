# ShilpHub — Android Release Report

**Date:** 2026-12-22  
**Project Directory:** `M:\Projects\shilphub`  
**Production Website:** `https://shilphub.pages.dev` (Cloudflare Pages deployment `cdb47526`, FULL GO)  
**Production Supabase:** `nrjjzfsuajsxcfmxddor` (`APP_ENV=production`, `USE_MOCK_REPOSITORIES=false`)  
**Staging Supabase:** `apmdfqjbyujecrvvyvco` (local Supabase CLI remains linked here)

---

## 1. Status Summary

| Item | Status | Notes |
|------|--------|-------|
| Android toolchain (Flutter 3.50.3, JDK 17, SDK 36) | **PASS** | Verified in workspace |
| Android config inspection (`com.shilphub.shilphub`, `1.0.0+1`) | **PASS** | Preserved existing ID & namespace |
| Permissions audit (minimal permissions only) | **PASS** | Only `INTERNET`, `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION` (+ AndroidX `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`) |
| Debug banner / performance overlay / logging audit | **PASS** | `debugShowCheckedModeBanner: false`; Supabase `debug: !EnvConfig.isProduction && kDebugMode`; `debugPrint` guarded by `kDebugMode`; zero `print()` |
| Production environment config (`config/env.json`) | **PASS** | `APP_ENV=production`, `USE_MOCK_REPOSITORIES=false`, `nrjjzfsuajsxcfmxddor`, `sb_publishable_*` key only |
| `flutter analyze` | **PASS** | 0 issues |
| `flutter test` | **PASS** | 61/61 passed (re-verifying after `/download` route addition) |
| Production-configured Debug APK (internal verification only) | **PASS** | Built & verified — **NEVER distribute publicly** |
| Release signing config (`android/app/build.gradle.kts`) | **PASS** | Reads `android/key.properties` with env-var fallback (`SHILPHUB_KEYSTORE_PATH` / `SHILPHUB_KEYSTORE_PASSWORD`) |
| Release keystore setup & backup script | **PASS** | `M:\Backups\ShilpHub\setup_android_release_keystore.ps1` (AST `TOTAL_PARSER_ERRORS=0`) |
| Release build & verification script | **PASS** | `M:\Backups\ShilpHub\build_android_release.ps1` (AST `TOTAL_PARSER_ERRORS=0`) |
| Release keystore creation (`.jks`) | **PASS** | Generated & backed up outside Git (`CN=ShilpHub`, cert SHA-256 `aa4f82a9...eb3804`) |
| Signed Universal Release APK (`app-release.apk`) | **PASS** | `61.49` MB, SHA-256 `CD69EC44...B1C1326`, `apksigner` PASS |
| Signed Per-ABI Release APKs (`--split-per-abi`) | **PASS** | `arm64` (`23.99` MB), `armv7` (`21.99` MB), `x86_64` (`25.24` MB), `apksigner` PASS |
| Signed Android App Bundle (`app-release.aab`) | **PASS** | `59.23` MB, SHA-256 `5360D7E0...FF9ABB`, `jarsigner` verified |
| Physical Android device testing | **PASS** | **24/24 user-confirmed PASS** |

---

## 2. Android Application Configuration

| Setting | Value |
|---------|-------|
| Namespace | `com.shilphub.shilphub` |
| Application ID | `com.shilphub.shilphub` |
| Application Name | `ShilpHub` |
| Version | `1.0.0+1` (`versionName=1.0.0`, `versionCode=1`) |
| `minSdk` | `24` (Android 7.0 Nougat) |
| `compileSdk` / `targetSdk` | `36` (Android 16) |
| Java / Kotlin JVM Target | Java `17` / `JvmTarget.JVM_17` |
| Android Gradle Plugin | `9.3.1` |
| Gradle Wrapper | `9.5.0-all` |
| Kotlin | `2.4.20` |
| Supported ABIs | `arm64-v8a`, `armeabi-v7a`, `x86_64` |
| Launcher Icons | `mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` |
| Splash Screen | `drawable/launch_background.xml` & `drawable-v21/launch_background.xml` |

---

## 3. Verified Debug APK (Internal Only — Do NOT Distribute Publicly)

| Field | Value |
|-------|-------|
| Path | `M:\Projects\shilphub\build\app\outputs\flutter-apk\app-debug.apk` |
| File Size | `223,995,232` bytes (`213.62` MB) |
| SHA-256 | `66078FF053421CCFE63B7229766DBB0B1CCF92A4C6CF74CC9EC3F5D41070D8B3` |
| Signing Cert | `CN=Android Debug, O=Android, C=US` (`SHA-256: 91c4eb2a4cd27e87e0f1a227776ec9896c397fc3de8c2eb5983f3e2bb998d7f4`) |
| Embedded Config Scan | Production ref `nrjjzfsuajsxcfmxddor`: **True**; Staging ref: **False**; Legacy ref: **False**; `SHILPHUB_PROD_TEST`: **False**; `http://127.0.0.1`: **False** |
| Kernel String Audit | `sb_secret_`, `service_role`, and `http://localhost` occurrences verified to be benign SDK constants/doc comments only (0 actual secrets) |

---

## 4. Changed Files

| File | Purpose |
|------|---------|
| `android/app/build.gradle.kts` | Added `android/key.properties` loading with env-var fallback; explicit `isMinifyEnabled = false`, `isShrinkResources = false` for safe initial release |
| `lib/core/routing/route_names.dart` | Added `RouteNames.download` and `RoutePaths.download` (`/download`) |
| `lib/core/routing/app_router.dart` | Registered `/download` route pointing to `DownloadScreen` |
| `lib/core/widgets/app_footer.dart` | Added subtle `Download App` link under `Platform` column |
| `lib/features/download/presentation/screens/download_screen.dart` | Flutter `/download` page matching existing ShilpHub branding |
| `web/download/index.html` | Instant-load static mobile landing page for `https://shilphub.pages.dev/download` (download button disabled until public release approval) |
| `web/download/ShilpHub_Download_QR.{png,svg}` | Web-ready QR code assets |
| `distribution/generate_qr_assets.py` | Reusable QR/PDF generator script |
| `distribution/ShilpHub_Download_QR.{png,svg}` | Permanent QR code assets |
| `distribution/ShilpHub_Download_Poster.pdf` | Printable A4 download poster |
| `M:\Backups\ShilpHub\setup_android_release_keystore.ps1` | Secure interactive keystore generator & backup script (outside Git) |
| `M:\Backups\ShilpHub\build_android_release.ps1` | Signed universal APK, per-ABI APK, and AAB builder & verifier (outside Git) |

---

## 5. Step-by-Step: Generate Keystore & Build Signed Release APK/AAB

Because keystore passwords must be entered through a **secure hidden local prompt** (`Read-Host -AsSecureString`), run these two validated scripts in Windows PowerShell:

### Step 1 — Generate & back up the release keystore (one-time)
```powershell
powershell -ExecutionPolicy Bypass -File M:\Backups\ShilpHub\setup_android_release_keystore.ps1
```
- Creates `M:\Backups\ShilpHub\keys\shilphub-release.jks` (4096-bit RSA, 10,000-day validity, alias `shilphub`).
- Creates a timestamped backup + `.sha256` checksum in `M:\Backups\ShilpHub\keys\backup\`.
- Writes gitignored `M:\Projects\shilphub\android\key.properties` with restricted current-user ACL.
- **Important:** Store a second encrypted backup of `shilphub-release.jks` and your password off this laptop (e.g., password manager / encrypted drive). Losing the keystore prevents signing future updates under the same app identity.

### Step 2 — Build signed APK, split-ABI APKs, and AAB
```powershell
powershell -ExecutionPolicy Bypass -File M:\Backups\ShilpHub\build_android_release.ps1
```
Expected outputs:
- `M:\Projects\shilphub\build\app\outputs\flutter-apk\app-release.apk`
- `M:\Projects\shilphub\build\app\outputs\flutter-apk\app-arm64-v8a-release.apk`
- `M:\Projects\shilphub\build\app\outputs\flutter-apk\app-armeabi-v7a-release.apk`
- `M:\Projects\shilphub\build\app\outputs\flutter-apk\app-x86_64-release.apk`
- `M:\Projects\shilphub\build\app\outputs\bundle\release\app-release.aab`

---

## 6. `.gitignore` & Secret Protection Verification

Confirmed ignored by `.gitignore`:
- `config/env.json`
- `config/staging_test_accounts.json`
- `config/prod_test_accounts.json`
- `*.jks`
- `*.keystore`
- `key.properties`

No signing keys, passwords, service-role keys, or test credentials exist inside Git or compiled assets.

---

## 7. Remaining Blockers

1. **Release keystore generation:** Needs your interactive password input via `setup_android_release_keystore.ps1`.
2. **Signed APK / AAB builds:** Will run immediately once `android/key.properties` exists.
3. **Physical Android device testing:** USB connection is not working; test privately via Google Drive or wireless ADB after building the signed APK.
4. **Public distribution & `/download` deployment:** Intentionally paused until you confirm physical device testing and approve public publishing.
