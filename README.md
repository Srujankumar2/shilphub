# ShilpHub

> **Connecting Construction. Building Together.**  
> *(Formerly BuildConnect)*

Cross-platform construction marketplace built with **Flutter**, **Riverpod**, **go_router**, and **Supabase** (`PostgreSQL` + `PostGIS` + `Auth` + `Realtime` + `RLS` + `Edge Functions`).

- **Primary platform:** Flutter Web (responsive desktop, tablet, mobile)
- **Secondary platform:** Android (shared Dart codebase; Android SDK setup pending on this machine)

---

## Architecture Highlights

- **One shared codebase** for Web and Android using adaptive breakpoints (`<600`, `600–1023`, `≥1024`).
- **One shared Supabase backend per environment** (`config/env.staging.json` vs `config/env.json`, both gitignored).
- **5 internal roles** (`user_roles` is authoritative; only the first 4 appear in public registration):
  - `contractor`, `worker`, `supplier`, `equipment_owner`, `super_admin` *(trusted manual provisioning only — see [ADMIN_PROVISIONING.md](ADMIN_PROVISIONING.md))*
- **8 core marketplace modules:** Workers, Jobs (+ Applications), Materials, Suppliers, Equipment, Rentals, Orders, and Realtime Chat.
- **17-section Super Admin dashboard:** Protected under `/admin*`, connected to live Supabase queries & audited RPCs with last-active-admin lock.
- **2 approved AI features (explainable rule-based scoring, NOT trained ML models):**
  1. **AI Worker–Job Matching** (skills, availability, experience, approx. proximity)
  2. **AI Material & Supplier Recommendation** (stock, price, approx. proximity, verification)
- **Strictly excluded:** AI Assistant / chatbot, Projects module, CCTV, CV safety detection, cost estimation, delay prediction, continuous GPS tracking.

---

## Local Setup & Commands

```powershell
# 1. Copy environment templates (never commit real keys!)
copy config\env.staging.example.json config\env.staging.json

# 2. Install packages, format, analyze, test
flutter pub get
dart format lib test
flutter analyze
flutter test

# 3. Run Flutter Web against staging
flutter run -d chrome --dart-define-from-file=config/env.staging.json

# 4. Build staging web bundle
flutter build web --dart-define-from-file=config/env.staging.json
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
