# ShilpHub — Migration Execution & Recovery Guide

**Status:** Static SQL ready (`001`–`007`) — **NOT executed against the live Supabase project.**

## 1. Final Migration Execution Order (001 → 007)

Execute sequentially in **Supabase Dashboard → SQL Editor** (or `supabase db push` on a linked staging project):

1. `supabase/migrations/20261220000001_extensions_and_types.sql`
2. `supabase/migrations/20261220000002_core_tables.sql`
3. `supabase/migrations/20261220000003_indexes_and_triggers.sql`
4. `supabase/migrations/20261220000004_security_functions_and_rls.sql`
5. `supabase/migrations/20261220000005_geo_and_atomic_rpcs.sql`
6. `supabase/migrations/20261220000006_security_hardening.sql`
7. `supabase/migrations/20261220000007_final_security_and_transaction_fixes.sql`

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

- **Storage:** `avatars` (2 MB, public), `material-images` (5 MB, public), `equipment-images` (5 MB, public), `chat-attachments` (10 MB, private signed URLs).
- **Realtime:** `messages`, `job_applications`, `orders`, `rentals` only (never `audit_logs`, `user_roles`, `saved_addresses`).

## 5. Safe Recovery

- Wrap individual migration runs in transactions where supported; never skip a failed migration.
- On empty dev DB only, drop tables in reverse FK order and remove `on_auth_user_created` trigger.
- On production with live data, never run `DROP TABLE`; use forward-fix migrations and Supabase backups/PITR.
