# ShilpHub

> **Connecting Construction. Building Together.**  
> *(Formerly BuildConnect)*

Cross-platform construction marketplace built with **Flutter**, **Riverpod**, **go_router**, and **Supabase** (`PostgreSQL` + `PostGIS` + `Auth` + `Realtime` + `RLS` + `Edge Functions`).

- **Primary platform:** Flutter Web (responsive desktop, tablet, mobile)
- **Secondary platform:** Android (shared Dart codebase; Android SDK installed; signed APKs verified)

---

## Architecture Highlights

- **One shared codebase** for Web and Android using adaptive breakpoints (`<600`, `600–1023`, `≥1024`).
- **One shared Supabase backend per environment** (`config/env.staging.json` vs `config/env.json`, both gitignored).
- **5 internal roles** (`user_roles` is authoritative; only the first 4 appear in public registration):
  - `contractor`, `worker`, `supplier`, `equipment_owner`, `super_admin` *(trusted manual provisioning only — see [ADMIN_PROVISIONING.md](ADMIN_PROVISIONING.md))*
- **8 core marketplace modules:** Workers, Jobs (+ Applications), Materials, Suppliers, Equipment, Rentals, Orders, and Realtime Chat.
- **17-section Super Admin dashboard:** Protected under `/admin*`, connected to live Supabase queries & audited RPCs with last-active-admin lock.
- **2 approved AI features (explainable rule-based scoring, NOT trained ML models):**
  1. **AI Worker–Job Matching** (skills, availability, experience, approx. proximity, wage)
  2. **AI Material & Supplier Recommendation** (stock, price, approx. proximity, verification)
- **Strictly excluded:** AI Assistant / chatbot, Projects module, CCTV, CV safety detection, cost estimation, delay prediction, continuous GPS tracking.

---

## Marketplace images

Storage: `material-images` and `equipment-images` are public-read by URL, 5 MiB each, JPEG/PNG/WebP only. Authenticated active suppliers and equipment owners respectively manage objects in their own UID folder. Anonymous listing is not granted. App validates header signatures (not full image integrity), uses unique non-overwriting paths and attempts orphan cleanup on failed inserts. Standalone edit screens, avatars and chat attachments are not implemented.

## Local Setup & Commands

```powershell
# 1. Copy environment templates (never commit real keys!)
if (!(Test-Path config\env.staging.json)) { Copy-Item config\env.staging.example.json config\env.staging.json }
# Fill the staging URL and publishable key locally; never use a secret key in Flutter.

# 2. Install packages, format, analyze, test
flutter pub get
 # Optional formatting: dart format lib test
flutter analyze
flutter test

# 3. Run Flutter Web against staging
flutter run -d chrome --dart-define-from-file=config/env.staging.json

# 4. Build staging web bundle
flutter build web --release --no-web-resources-cdn --dart-define-from-file=config/env.staging.json
```

---

## Key Documentation

- [PROJECT_REQUIREMENTS.md](PROJECT_REQUIREMENTS.md) — approved scope & exclusions
- [PROJECT_STATUS.md](PROJECT_STATUS.md) — live phase progress & test status
- [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) — 16 tables, PostGIS & RPC architecture
- [SECURITY_POLICIES.md](SECURITY_POLICIES.md) — RLS & least-privilege column grants
- [DATABASE_TEST_REPORT.md](DATABASE_TEST_REPORT.md) — live staging test results
- [ADMIN_PROVISIONING.md](ADMIN_PROVISIONING.md) — secure manual `super_admin` setup
- [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) — GitHub, hosting, Edge Functions, Android APK, and production cutover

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
