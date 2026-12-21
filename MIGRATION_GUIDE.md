# ShilpHub — Migration Execution & Recovery Guide

**Status:** Migrations `001`–`011` applied on staging; production migration state must be inspected.

## 1. Final Migration Execution Order (001 → 011)

For a verified empty database, apply in order. For existing databases, inspect schema and migration history first; never blindly replay migrations. Migrations 010 and 011 were manually applied on staging; reconcile CLI history before any db push. Production requires explicit approval and backup.

1. `supabase/migrations/20261220000001_extensions_and_types.sql`
2. `supabase/migrations/20261220000002_core_tables.sql`
3. `supabase/migrations/20261220000003_indexes_and_triggers.sql`
4. `supabase/migrations/20261220000004_security_functions_and_rls.sql`
5. `supabase/migrations/20261220000005_geo_and_atomic_rpcs.sql`
6. `supabase/migrations/20261220000006_security_hardening.sql`
7. `supabase/migrations/20261220000007_final_security_and_transaction_fixes.sql`

8. `20261220000008_explicit_api_permissions.sql` — explicit API permissions
9. `20261220000009_route_rate_limit.sql` — route rate limiting
10. `20261221000010_rental_concurrency_fix.sql` — equipment-level transaction advisory lock before rental row lock; GiST overlap constraint retained
11. `20261221000011_storage_configuration.sql` — marketplace image buckets and owner/role-scoped policies

## 2. Post-Migration Verification & Authorization Tests

1. Run `DATABASE_REVIEW/verify_migrations.sql` (read-only).
2. On a **staging** database, run `supabase/tests/rls_authorization_tests.sql` (wrapped in `BEGIN ... ROLLBACK`).
3. Also perform a two-session concurrency test for simultaneous `place_material_order()` calls on low stock and overlapping `update_rental_status(..., 'approved')` calls (cannot be simulated in a single rolled-back SQL script).

## 3. Manual Super Admin Provisioning

```sql
INSERT INTO public.user_roles (user_id, role, assigned_by)
VALUES ('<TRUSTED_USER_UUID>'::uuid, 'super_admin', '<TRUSTED_USER_UUID>'::uuid)
ON CONFLICT (user_id, role) DO NOTHING;
```

## 4. Planned Storage Buckets & Realtime

- Storage: `material-images` and `equipment-images` are public-read by URL, 5 MiB each, JPEG/PNG/WebP only. Authenticated active suppliers and equipment owners respectively manage objects in their own UID folder. Anonymous listing is not granted. App validates header signatures (not full image integrity), uses unique non-overwriting paths and attempts orphan cleanup on failed inserts. Standalone edit screens, avatars and chat attachments are not implemented.
- **Realtime:** `messages`, `job_applications`, `orders`, `rentals` only (never `audit_logs`, `user_roles`, `saved_addresses`).

## 5. Safe Recovery

- Wrap individual migration runs in transactions where supported; never skip a failed migration.
- Prefer a disposable fresh development database for migration rehearsal; destructive reset requires explicit approval.
- On production with live data, never run `DROP TABLE`; use forward-fix migrations and Supabase backups/PITR.

## Phase 2 verification update (2026-12-21)

Website and Storage development passed reported staging checks: 9 categories passed, 0 failed, 1 skipped (Android SDK absent). Flutter: 54/54; analysis: 0 issues; Storage: 17/17; Playwright: 17 passed, 10 intentional skips; route burst: HTTP 400: 20, HTTP 429: 2. Live database suite passed; latest exact subtest count was not reported. Flutter and Storage were rerun separately after corrections; a clean unified rerun remains pending. See [PHASE_2_WEBSITE_COMPLETION_REPORT.md](PHASE_2_WEBSITE_COMPLETION_REPORT.md).

Production remains untouched during this work. Phase 1 complete; Phase 2 documentation, final regression and GitHub publication pending; Phase 3 native Android; Phase 4 production deployment; Phase 5 beta launch, then stop for approval. No additional features authorized.
