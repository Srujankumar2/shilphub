# ShilpHub — Independent Database Security Review Report

**Last Updated:** 2026-12-20  
**Migrations Covered:** `001` through `007`  
**Runtime Execution Status:** **NOT executed** (no local PostgreSQL, Docker, or Supabase CLI installed on this machine; live cloud database untouched). Static inspection ONLY — do **not** treat static review as runtime verification.

---

## Historical static review: Complete Resolution Matrix (S-01 → S-21)

| ID | Area | Fix Implemented in Migration | Status (Static) |
| :-: | :--- | :--- | :---: |
| **S-01/S-02** | Direct writes & price forgery | `006` + `007`: Dropped direct `INSERT`/`UPDATE` policies on `orders`, `order_items`, `rentals`; all totals computed server-side | Resolved |
| **S-03** | Account suspension | `006` + `007`: `is_active_account()` enforced across write policies & RPCs | Resolved |
| **S-04** | Profile contact exposure | `006`: Dropped `profiles_select_marketplace`; added column-scoped `get_marketplace_profiles()` | Resolved |
| **S-05** | `SECURITY DEFINER` grants | `006` + `007`: Explicit `REVOKE`/`GRANT` + `SET search_path` | Resolved |
| **S-06** | `super_admin` self-assignment | `003` + `004`: Blocked in `handle_new_auth_user()` & `user_roles` RLS | PASS |
| **S-07** | Recursive RLS | `004` + `007`: `SECURITY DEFINER` helpers + trigger for profile protected columns | PASS |
| **S-08** | `saved_addresses` privacy | `004` + `007`: Owner-only SELECT + active-owner writes | PASS |
| **S-09** | Private messages | `004` + `007`: Strictly member-only; no blanket admin read | PASS |
| **S-10** | Concurrency & overlaps | `002` + `005` + `007`: `FOR UPDATE` row locks + GiST `EXCLUDE` constraint | PASS |
| **S-11** | Protected `audit_logs` | `003` + `007`: Append-only trigger + `log_admin_event` revoked from clients | PASS |
| **S-12** | Conversation privacy & duplicate DMs | `007`: Dropped self-join policies; added `direct_key UNIQUE`, `get_or_create_direct_conversation()`, `mark_conversation_read()`, `protect_message_identity()` | Resolved |
| **S-13** | Private location protection | `007`: Added rounded `approx_*` (~1.1 km) public coords; revoked exact `warehouse_address`/`yard_address`/`latitude`/`longitude`/`geo_point` from `anon`/`authenticated`; updated `find_nearby_*` RPCs to use `approx_geo_point`; audited `get_listing_exact_address()` | Resolved |
| **S-14** | Suspended admins & remaining write bypasses | `007`: `has_role()` checks `profiles.account_status = 'active'` (suspended admins immediately lose privileges); added `is_active_account()` to `profiles`, `job_applications`, `saved_addresses`, `messages` | Resolved |
| **S-15** | Server-side rental pricing | `007`: Removed client `duration_units`; server calculates `CEIL` duration per `price_unit`, validates availability & active owner, stores `rental_price_snapshot` | Resolved |
| **S-16** | Order/rental state machines | `007`: Strict forward transitions enforced in `update_order_status()` and `update_rental_status()` (matching Flutter enums; owner rejection = `requested -> cancelled`) | Resolved |
| **S-17** | Idempotent stock restoration | `007`: `stock_restored_at` guarantees one-time restoration with ordered `FOR UPDATE` locks; enforces `<= 3` decimal precision on `p_quantity` | Resolved |
| **S-18** | Authorization tests | `rls_authorization_tests.sql`: Rewritten with exact SQLSTATE checks (`42501`, `P0001`), `ROW_COUNT` assertions, zero broad `WHEN OTHERS`, positive + negative tests | Resolved |
| **S-19** | Super Admin governance & last-admin lock | `007`: Dropped direct `user_roles`/`profiles` admin policies; added `admin_assign_role`, `admin_revoke_role`, `admin_set_account_status`, `admin_set_verification` with `pg_advisory_xact_lock` last-active-admin protection + automatic audit logs; revoked client `log_admin_event` | Resolved |
| **S-20** | Function grants, `anon` RLS safety & `private` schema | `007`: Created non-exposed `private` schema; guarded `is_active_account`/`has_role`/`is_super_admin` for `auth.uid() IS NULL` and granted `EXECUTE` to `anon, authenticated` so public marketplace queries never fail; revoked direct writes to `geo_point`/`approx_*`; set `search_path = public, extensions, pg_temp` for PostGIS | Resolved |
| **S-21** | Duplicate transactions | `007`: Added partial unique `idempotency_key` indexes on `orders` and `rentals` and lookup checks inside both RPCs | Resolved |

---

## Additional Completeness Checks Verified in `007`

- Workers cannot self-set `rating` or `completed_jobs` (`trg_worker_protect_metrics`).
- Workers cannot insert pre-accepted `job_applications` (`WITH CHECK ... status = 'pending'`).
- Contractors cannot alter `job_id` or `worker_id` on existing applications (`trg_job_apps_protect_identity`).
- Users cannot insert `reports` with pre-populated moderation fields (`status = 'open'`, reviewer fields `NULL`).
- Suspended or archived suppliers/owners cannot receive new orders or rentals.
- `ADMIN_UI_PREVIEW` remains strictly client-side and always `false` when `APP_ENV=production`.

## Subsequent staging security verification

Storage: `material-images` and `equipment-images` are public-read by URL, 5 MiB each, JPEG/PNG/WebP only. Authenticated active suppliers and equipment owners respectively manage objects in their own UID folder. Anonymous listing is not granted. App validates header signatures (not full image integrity), uses unique non-overwriting paths and attempts orphan cleanup on failed inserts. Standalone edit screens, avatars and chat attachments are not implemented.

Migration 010 serializes rental status updates per equipment before row locking; existing overlap exclusion remains. Staging concurrency suite passed after this fix. Historical static findings above are retained; this is not an independent production security audit.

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
