# ShilpHub — Deployment, GitHub, Routing & Android Guide

> **CRITICAL:** Never commit `config/env.json`, `config/env.staging.json`, `config/staging_test_accounts.json`, passwords, `service_role` keys, or API tokens.

---

## 1. Hosting Recommendation (Flutter Web)

**Recommended:** **Cloudflare Pages** (Free tier — unlimited bandwidth, fast global CDN, automatic SPA support via `web/_redirects`, custom HTTPS domain).  
**Alternative:** **Vercel** (Free Hobby tier — SPA rewrite & security headers preconfigured in `vercel.json`).

### Deploy `build/web`
- **Production build (only after explicit sign-off):**
  ```powershell
  flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/env.json
  ```
- **Staging build:**
  ```powershell
  flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/env.staging.json
  ```
- Upload the generated `build/web` directory to Cloudflare Pages or Vercel.

### Supabase Auth Redirect URLs (Required!)
In **Supabase Dashboard → Authentication → URL Configuration**, add:
- **Site URL:** `https://<your-deployed-domain>`
- **Redirect URLs:**
  - `https://<your-deployed-domain>/**`
  - `http://localhost:*/**` *(staging/local dev only)*

---

## 2. OpenRouteService Road Routing Setup (Server-Side Secret)

ShilpHub uses the **`supabase/functions/calculate-route`** Edge Function so your OpenRouteService API key never ships in Flutter Web or Android.

1. Create a free API key at [openrouteservice.org](https://openrouteservice.org/).
2. Install the Supabase CLI and log in (`supabase login`).
3. Set the secret & deploy to **staging** first:
   ```powershell
   supabase secrets set OPENROUTESERVICE_API_KEY=<YOUR_KEY> --project-ref apmdfqjbyujecrvvyvco
   supabase functions deploy calculate-route --project-ref apmdfqjbyujecrvvyvco
   ```
4. Repeat on production (`nrjjzfsuajsxcfmxddor`) only after staging verification.
5. Without this secret, ShilpHub safely falls back to showing clearly labeled **approximate straight-line distances** and never fabricates road routes.

---

## 3. Private GitHub Repository Setup

1. Create a **Private** repository named `shilphub` on GitHub (do **not** initialize with README/LICENSE).
2. Configure your local Git identity (if unset):
   ```powershell
   git config user.name "<Your Name>"
   git config user.email "<your-email@example.com>"
   ```
3. For a new repository only, configure origin if absent. For the existing repository verify origin, branch and remote history before pushing an audited commit; never force push. Example for a new repository:
   ```powershell
   git remote add origin https://github.com/<your-username>/shilphub.git
   git branch -M main
   git push -u origin main
   ```

---

## 4. Android SDK Setup & APK Build Guide

**Current machine status (`flutter doctor -v`):** Android SDK is **installed and verified**.

### Install Android SDK
1. Install **Android Studio** from https://developer.android.com/studio.
2. During first-launch setup, install:
   - Android SDK Platform (latest stable)
   - Android SDK Command-line Tools (latest)
   - Android SDK Build-Tools
   - Android Emulator (optional)
3. Accept licenses & verify:
   ```powershell
   flutter doctor --android-licenses
   flutter doctor -v
   ```

### App Metadata Already Prepared
- **App label:** `ShilpHub` (`android/app/src/main/AndroidManifest.xml`)
- **Package ID:** `com.shilphub.shilphub` (`android/app/build.gradle.kts`)
- **Permissions:** `INTERNET`, `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION` *(one-shot GPS only; **no** `ACCESS_BACKGROUND_LOCATION`)*
- **Shared Supabase backend:** Both Web and Android connect to the same Supabase project via `--dart-define-from-file`.

### Build APKs
```powershell
# Staging APK
flutter build apk --release --dart-define-from-file=config/env.staging.json

# Production APK (after production cutover)
flutter build apk --release --dart-define-from-file=config/env.json
```

---

## 5. Production Cutover Checklist (Do Not Execute Until Approved)

1. Re-run the complete staging regression suite (`config/staging_test_accounts.json` + `supabase/tests/staging_api_and_concurrency_tests.ps1`).
2. Back up production Supabase (`nrjjzfsuajsxcfmxddor`).
3. Inspect production schema and migration history, rehearse on a fresh database, reconcile manually applied staging migrations, and apply only verified pending migrations from `001`–`011` and run `DATABASE_REVIEW/verify_migrations.sql`.
4. Provision your production `super_admin` account manually following [ADMIN_PROVISIONING.md](ADMIN_PROVISIONING.md).
5. Deploy `calculate-route` Edge Function with your production `OPENROUTESERVICE_API_KEY`.
6. Update Supabase Auth **Site URL** and **Redirect URLs** for your live web domain.
7. Build and deploy `build/web` (`config/env.json`).

Before production builds, verify `APP_ENV=production` and correct project reference. Review hosting limits and OpenStreetMap tile usage policy. Native signing and testing are Phase 3; production cutover is Phase 4.

## Phase 2 verification update (2026-12-21)

Historical Phase 2 website and Storage results: 9 categories passed, 0 failed, 1 skipped (Android SDK unavailable during Phase 2). Flutter: 54/54; analysis: 0 issues; Storage: 17/17; Playwright: 17 passed, 10 intentional skips; route burst: HTTP 400: 20, HTTP 429: 2. Live database suite passed; latest exact subtest count was not reported. Flutter and Storage were rerun separately after corrections; a clean unified rerun subsequently passed. See [PHASE_2_WEBSITE_COMPLETION_REPORT.md](PHASE_2_WEBSITE_COMPLETION_REPORT.md).

Production remains untouched during this work. Phase 1 complete; Phase 2 completed and pushed to GitHub; Phase 3 native Android; Phase 4 production deployment; Phase 5 beta launch, then stop for approval. No additional features authorized.

## Phase 3 verification update (2026-12-21)

- Android SDK installed and verified.
- Java 17, Android API 36, Build Tools 36.0.0.
- Debug and signed release APK builds passed.
- Universal, ARM64, ARM32 and x86_64 APKs verified.
- Release signing uses temporary environment variables.
- Flutter analyze: 0 issues.
- Flutter tests: 54/54 passed.
- Supabase tests: 40/40 passed.
- Storage security: 17/17 passed.
- Playwright: 17 passed, 10 intentional skips.
- Route rate limiting: PASS.
- Consolidated: 9 PASS, 0 FAIL, 1 SKIPPED.
- Native Android integration testing deferred.
- Phase 1 and Phase 2 completed.
- Phase 2 GitHub commit: 721a369.
- Phase 3 build verification completed.
- Encrypted keystore backup remains unverified.
- Phase 4 production deployment pending.
- Phase 5 beta launch is the final approved milestone.
- Production remains untouched.
