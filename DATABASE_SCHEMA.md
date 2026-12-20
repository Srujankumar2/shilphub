# ShilpHub — Unified Supabase PostgreSQL Schema & Security Guide

**Status:** Migrations `001`–`007` drafted in `supabase/migrations/` — **NOT yet executed against the live cloud database.**  
**Database Engine:** PostgreSQL + `pgcrypto` + `postgis` + `btree_gist` (one unified DB for Flutter Web, Android, and Super Admin).

---

## 1. Final Migration Execution Order (001 → 007)

1. `20261220000001_extensions_and_types.sql` — extensions & shared triggers
2. `20261220000002_core_tables.sql` — all **16 approved tables**, constraints, FK rules, `EXCLUDE USING gist` rental overlap guard
3. `20261220000003_indexes_and_triggers.sql` — B-tree, GIN, PostGIS GIST spatial indexes, triggers, `handle_new_auth_user()` signup guard
4. `20261220000004_security_functions_and_rls.sql` — `SECURITY DEFINER` helpers & RLS enabled on all 16 tables
5. `20261220000005_geo_and_atomic_rpcs.sql` — PostGIS nearby RPCs & base transaction RPCs
6. `20261220000006_security_hardening.sql` — **S-01 to S-05** remediation
7. `20261220000007_final_security_and_transaction_fixes.sql` — **S-12 to S-21** remediation + completeness invariants (`approx_*` public coordinates, column-level grants, `private` schema, atomic DMs, server-calculated CEIL rental pricing, order/rental state machines, one-time stock restoration, last-active-admin lock, idempotency keys)

---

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

- **Storage buckets (planned):** `avatars`, `material-images`, `equipment-images`, `chat-attachments` (private signed URLs).
- **Realtime (planned):** `messages`, `job_applications`, `orders`, `rentals` only (never `audit_logs`, `user_roles`, `saved_addresses`).
- **AI features (exactly 2):** `AI Worker–Job Matching` and `AI Material & Supplier Recommendation` reading authorized listing fields + approximate PostGIS `distance_km`.
