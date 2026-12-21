# ShilpHub — Unified Supabase PostgreSQL Schema & Security Guide

**Status:** Migrations `001`–`011` present locally and applied on staging; production state must be inspected before deployment.
**Database Engine:** PostgreSQL + `pgcrypto` + `postgis` + `btree_gist` (one unified DB for Flutter Web, Android, and Super Admin).

---

## 1. Final Migration Execution Order (001 → 011)

1. `20261220000001_extensions_and_types.sql` — extensions & shared triggers
2. `20261220000002_core_tables.sql` — all **16 approved tables**, constraints, FK rules, `EXCLUDE USING gist` rental overlap guard
3. `20261220000003_indexes_and_triggers.sql` — B-tree, GIN, PostGIS GIST spatial indexes, triggers, `handle_new_auth_user()` signup guard
4. `20261220000004_security_functions_and_rls.sql` — `SECURITY DEFINER` helpers & RLS enabled on all 16 tables
5. `20261220000005_geo_and_atomic_rpcs.sql` — PostGIS nearby RPCs & base transaction RPCs
6. `20261220000006_security_hardening.sql` — **S-01 to S-05** remediation
7. `20261220000007_final_security_and_transaction_fixes.sql` — **S-12 to S-21** remediation + completeness invariants (`approx_*` public coordinates, column-level grants, `private` schema, atomic DMs, server-calculated CEIL rental pricing, order/rental state machines, one-time stock restoration, last-active-admin lock, idempotency keys)

---

8. `20261220000008_explicit_api_permissions.sql` — explicit API permissions
9. `20261220000009_route_rate_limit.sql` — route rate limiting
10. `20261221000010_rental_concurrency_fix.sql` — equipment-level transaction advisory lock before rental row lock; GiST overlap constraint retained
11. `20261221000011_storage_configuration.sql` — marketplace image buckets and owner/role-scoped policies

## 2. Core Tables (16) & Key New Columns from `007`

| Table | Key Columns Added / Enforced | Dart Model Compatibility |
| :--- | :--- | :--- |
| `profiles` | `approx_latitude`, `approx_longitude`, `approx_geo_point`, privileged column trigger | `ProfileModel` (compatible) |
| `worker_profiles` | `approx_*`, protected `rating` & `completed_jobs` trigger | `WorkerProfileModel` (compatible) |
| `jobs` | `approx_*`, active contractor check | `JobModel` (compatible) |
| `job_applications` | `status = 'pending'` required on insert, immutable `job_id`/`worker_id` | `JobApplicationModel` (compatible) |
| `materials` | `quantity numeric(14,3)`, `approx_*`, `warehouse_address`/exact coords revoked from public `SELECT` | `MaterialModel` (compatible) |
| `equipment` | `rental_price`, `price_unit`, `approx_*`, `yard_address`/exact coords revoked from public `SELECT` | `EquipmentModel` (compatible) |
| `orders` | `stock_restored_at`, `idempotency_key`, immutable snapshot, strict state machine | `OrderModel` (compatible) |
| `order_items` | `quantity numeric(14,3)`, generated `line_total` | `OrderItemModel` (compatible) |
| `rentals` | `rental_price_snapshot`, `idempotency_key`, CEIL server duration, GiST overlap guard | `RentalModel` (compatible) |
| `conversations` | `direct_key UNIQUE` (prevents duplicate DMs) | `ConversationModel` (compatible) |
| `conversation_members` | Managed strictly via atomic RPCs (`get_or_create_direct_conversation`, `mark_conversation_read`) | Join table |
| `messages` | Immutable `conversation_id`/`sender_id`/`created_at`, active member required | `MessageModel` (compatible) |
| `saved_addresses` | Strictly owner-only (`SELECT`, active-only `INSERT`/`UPDATE`/`DELETE`) | `SavedAddressModel` (compatible) |
| `user_roles` | Direct client writes dropped; managed via audited admin RPCs + last-admin lock | `UserRoleRecord` (compatible) |
| `reports` | Insert forced to `status = 'open'`, reviewer fields `NULL` | `ReportModel` (compatible) |
| `audit_logs` | Append-only; `log_admin_event()` revoked from clients | `AuditLogModel` (compatible) |

---

## 3. Server-Side Rental Pricing & Rounding Rules (S-15)

`request_equipment_rental()` ignores any client duration and computes billable units server-side from `(end_date - start_date)`:
- **`hourly`:** `GREATEST(1, CEIL(seconds / 3600.0))`
- **`daily`:** `GREATEST(1, CEIL(seconds / 86400.0))`
- **`weekly`:** `GREATEST(1, CEIL(seconds / 604800.0))`

Stores `rental_price_snapshot` captured from `equipment.rental_price` at request time.

---

## 4. Storage, Realtime & AI Data Notes

- Storage: `material-images` and `equipment-images` are public-read by URL, 5 MiB each, JPEG/PNG/WebP only. Authenticated active suppliers and equipment owners respectively manage objects in their own UID folder. Anonymous listing is not granted. App validates header signatures (not full image integrity), uses unique non-overwriting paths and attempts orphan cleanup on failed inserts. Standalone edit screens, avatars and chat attachments are not implemented.
- **Realtime (planned):** `messages`, `job_applications`, `orders`, `rentals` only (never `audit_logs`, `user_roles`, `saved_addresses`).
- **AI features (exactly 2):** `AI Worker–Job Matching` and `AI Material & Supplier Recommendation` reading authorized listing fields + approximate PostGIS `distance_km`.

## Phase 2 verification update (2026-12-21)

Website and Storage development passed reported staging checks: 9 categories passed, 0 failed, 1 skipped (Android SDK absent). Flutter: 54/54; analysis: 0 issues; Storage: 17/17; Playwright: 17 passed, 10 intentional skips; route burst: HTTP 400: 20, HTTP 429: 2. Live database suite passed; latest exact subtest count was not reported. Flutter and Storage were rerun separately after corrections; a clean unified rerun remains pending. See [PHASE_2_WEBSITE_COMPLETION_REPORT.md](PHASE_2_WEBSITE_COMPLETION_REPORT.md).

Production remains untouched during this work. Phase 1 complete; Phase 2 documentation, final regression and GitHub publication pending; Phase 3 native Android; Phase 4 production deployment; Phase 5 beta launch, then stop for approval. No additional features authorized.
