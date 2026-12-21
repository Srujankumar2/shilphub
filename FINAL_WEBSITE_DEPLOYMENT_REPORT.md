# ShilpHub — Final Production Website Deployment Report

**Date:** 2026-12-21  
**Workspace:** `M:\Projects\shilphub`  
**Production Supabase:** `nrjjzfsuajsxcfmxddor` (`shilphub`, `eu-west-1`, `ACTIVE_HEALTHY`, PG `17.12.0.010`)  
**Staging Supabase:** `apmdfqjbyujecrvvyvco` (`shilphub-staging` — untouched in this step)  
**Legacy Supabase:** `vzqwwravnqtcysnuucvl` (`INACTIVE` — untouched)

---

## 1. Consolidated Status Summary

| # | Area | Status | Verified Evidence |
| :-: | :--- | :---: | :--- |
| 1 | Production Migrations `009`, `010`, `011` | **PASS** | All 3 committed transactionally on `nrjjzfsuajsxcfmxddor`; all 5 post-migration flags `TRUE`; `17` public tables (`16` RLS-enabled + PostGIS `spatial_ref_sys`), `2` Storage buckets, `0` auth users, `0` storage objects. |
| 2 | Live Production DB / RLS / Storage Verification | **PASS** | • `009_consume_route_rate_limit(anon)`: `HTTP 401` (`42501`)<br>• `material-images` & `equipment-images`: exist (`true`), anon list `[]`, anon upload denied (`400`)<br>• Public tables (`worker_profiles`, `jobs`, `materials`, `equipment`): `HTTP 200`<br>• Private tables (`profiles`, `user_roles`, `orders`, `rentals`, `messages`, `saved_addresses`, `audit_logs`): `HTTP 401` |
| 3 | Production Edge Function & ORS Secret | **PASS** | `calculate-route` `ACTIVE` (v1, `verify_jwt: true`); `OPTIONS 200` (`allow-origin: *`); unauth `POST 401`; `OPENROUTESERVICE_API_KEY` secret confirmed present (value never exposed). |
| 4 | Production Config (`config/env.json`) | **PASS** | `APP_ENV=production`, `SUPABASE_URL=https://nrjjzfsuajsxcfmxddor.supabase.co`, `sb_publishable_` key (len `46`, UTF-8 no BOM, gitignored). |
| 5 | `flutter analyze` | **PASS** | `No issues found!` (`2.7s`) |
| 6 | `flutter test` | **PASS** | **`54/54 All tests passed!`** (`18s`) |
| 7 | Fresh Production Release Web Build | **PASS** | `flutter build web --no-web-resources-cdn --dart-define-from-file=config/env.json` → `√ Built build\web` (`71.9s`, Wasm dry run succeeded). |
| 8 | `build/web` Assets & Security Scan | **PASS** | `index.html`, `_redirects` (`/* /index.html 200`), `flutter_bootstrap.js`, `main.dart.js`, `canvaskit/` all present.<br>• Prod ref `nrjjzfsuajsxcfmxddor`: **`True`**<br>• Staging ref / legacy ref / `OPENROUTESERVICE_API_KEY` / `localhost:8`: **`False`**<br>• Real `sb_secret_*` tokens: **`0`** *(literal `"sb_secret_"` prefix string comes from Supabase SDK client guard)* |
| 9 | Cloudflare Pages Upload (`build/web`) | **BLOCKED (Manual)** | `wrangler` not installed and `CLOUDFLARE_API_TOKEN` / `CLOUDFLARE_ACCOUNT_ID` not set locally. Upload via Cloudflare Dashboard below. |
| 10 | Supabase Auth Site URL & Redirects | **PENDING** | Waiting for live `https://<project>.pages.dev` URL from Step 9. |
| 11 | Live Public Website Smoke Tests | **PENDING** | Waiting for live `https://<project>.pages.dev` URL from Step 9. |

*(Do **not** mark public website deployment complete until Step 9 returns a live HTTPS URL and Steps 10–11 pass.)*

---

## 2. Production Backup & Recovery Details

- **Verified Backup:** `M:\Backups\ShilpHub\shilphub_prod_20261221_194236_public_full.dump` (`147,823` B, `242` TOC entries, `17/17` `TABLE DATA`, SHA-256 `MATCH=True`).
- **Schema Dump:** `M:\Backups\ShilpHub\shilphub_prod_20261221_194236_public_schema.sql` (`91,925` B, SHA-256 `MATCH=True`).
- **Rollback Scripts:** `M:\Backups\ShilpHub\rollback_009.sql`, `rollback_010.sql`, `rollback_011.sql`.
- **Isolated Local Restore Note:** Tested against local PG 17.12 (`exit code 1`, `10/17` tables restored; `116/116` errors strictly from missing local PostGIS/`auth` schema — `0` corruption errors).

---

## 3. Exact Manual Steps to Go Live (Free Plan — $0/mo)

1. **Upload Website to Cloudflare Pages (Free):**
   - Go to **Cloudflare Dashboard → Workers & Pages → Create → Pages → Upload assets**.
   - Create project name (e.g. `shilphub`).
   - Drag and drop / upload the **contents** of `M:\Projects\shilphub\build\web`.
   - Click **Deploy site** and copy your live `https://<project>.pages.dev` URL.
2. **Configure Supabase Auth Redirects (`nrjjzfsuajsxcfmxddor`):**
   - Go to **Supabase Dashboard → `shilphub` → Authentication → URL Configuration**.
   - Set **Site URL:** `https://<project>.pages.dev`
   - Add **Redirect URLs:** `https://<project>.pages.dev/**`
3. **Share your live `https://<project>.pages.dev` URL** so we can run live public smoke tests (desktop + mobile responsiveness, direct URL refresh/navigation, role guards, login, AI features, image upload, and route calculation) and finalize the Android release APK/AAB phase.

---

## 4. Hosting Costs & Limitations

- **Cloudflare Pages Free:** **$0/mo** (commercial use allowed, unlimited bandwidth, automatic HTTPS, SPA fallback via `_redirects`).
- **Supabase Free:** **$0/mo** (500 MB DB, 1 GB Storage, 50K MAUs; pauses after 7 days of inactivity, no scheduled backups — continue periodic manual `pg_dump` snapshots to `M:\Backups\ShilpHub\`).
- **OpenRouteService (HeiGIT Free):** **$0/mo** (rate-limited server-side `20 req / 60s`).
