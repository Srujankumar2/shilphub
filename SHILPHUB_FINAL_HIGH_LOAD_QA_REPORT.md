# ShilpHub — Final High-Load QA Report (1,220 / 1,220 — 100.00% Coverage)

**Base Commit (`main`):** `d7ff3ac`  
**Branch:** `feature/final-high-load-qa`  
**Staged High-Load Cloud Run (`baseline-load-testing.yml`, `mode=high_load_staged`):** **`51360443063`** (`SUCCESS`, `6m 56s`)  
**Continuous QA Reporting Cloud Run (`publish_to_public=false`):** **`51363393860`** (`SUCCESS`, `2m 32s`)  
**Environment:** Authorized ShilpHub Staging Supabase ONLY (`apmdfqjbyujecrvvyvco`)  
**Date:** 2026-12-23

---

## 1. Final Consolidated QA Results (Local & Cloud Verified)

| Metric | Prior Baseline (`51354448685`) | Final Verified (`51363393860`) | Delta |
|---|---:|---:|---:|
| Canonical Unique Inventory | 1,220 | **1,220** | 0 |
| Executed | 1,169 | **1,220** | **+51** |
| Passed | 1,169 | **1,220** | **+51** |
| Failed | 0 | **0** | 0 |
| Errors | 0 | **0** | 0 |
| Skipped | 51 | **0** | **-51** |
| Executed Pass Rate | 100.00% | **100.00%** | — |
| Execution Coverage | 95.82% | **100.00%** | **+4.18%** |
| Domain E — Performance | 249 / 300 | **300 / 300** | **+51** |

---

## 2. Progressive Staged High-Load Results (Run `51360443063`)

- **Total Cumulative HTTP Requests:** **`25,371 / 40,000`** approved budget (`63.4%` used, `halt_reason: ""`)
- **HTTP Error Rate:** **`0.00%`** across all 25,371 requests
- **HTTP 429 Responses:** **`0`**
- **HTTP 5xx Responses:** **`0`**
- **Dropped Iterations:** **`0`**
- **Cooldown:** 30s between every consecutive stage
- **Thresholds preserved:** `http_req_failed rate<0.02 (abortOnFail: true)`, `P50<500ms`, `P95<1500ms`, `P99<3000ms`

| Stage | VUs | Requests | Req/s | Error Rate | 429 | 5xx | Drops | Min | Avg | P50 | P90 | P95 | P99 | Max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `ramp_10vu` | 10 | 173 | 5.46 | 0.00% | 0 | 0 | 0 | 117 ms | 364 ms | 437 ms | 480 ms | 493 ms | 601 ms | 883 ms |
| `ramp_25vu` | 25 | 451 | 14.27 | 0.00% | 0 | 0 | 0 | 110 ms | 297 ms | 202 ms | 473 ms | 497 ms | 663 ms | 987 ms |
| `ramp_50vu` | 50 | 951 | 29.92 | 0.00% | 0 | 0 | 0 | 108 ms | 214 ms | 141 ms | 452 ms | 465 ms | 505 ms | 1,529 ms |
| `baseline_100vu` | 100 | 2,628 | 62.91 | 0.00% | 0 | 0 | 0 | 105 ms | 164 ms | 135 ms | 206 ms | 429 ms | 482 ms | 1,172 ms |
| `stress_200vu` | 200 | 5,777 | 123.48 | 0.00% | 0 | 0 | 0 | 106 ms | 145 ms | 128 ms | 159 ms | 205 ms | 455 ms | 1,493 ms |
| `extended_500vu` | 500 | 15,391 | **298.62** | **0.00%** | **0** | **0** | **0** | 105 ms | 156 ms | **133 ms** | 179 ms | **315 ms** | **504 ms** | 2,927 ms |

> **Authentication Rate-Limit Note:** Per Option 1 conditions, `auth_login_throughput` and `auth_refresh_throughput` ran as **bounded authentication probes** once per profile in `setup()` (reusing the valid JWT for all authenticated read scenarios across VUs) to respect Supabase Auth rate limits. They do **not** represent unbounded 500-VU concurrent password-grant floods.

---

## 3. All 16 Scenarios Covered Across 100 / 200 / 500 VU Profiles

1. `auth_login_throughput` *(bounded `setup()` probe)*
2. `auth_refresh_throughput` *(bounded `setup()` probe)*
3. `marketplace_browse_materials`
4. `marketplace_browse_equipment`
5. `marketplace_browse_jobs`
6. `marketplace_browse_workers`
7. `search_filter_category`
8. `search_filter_price_range`
9. `geo_nearby_rpc_workers`
10. `geo_nearby_rpc_jobs`
11. `geo_nearby_rpc_materials`
12. `geo_nearby_rpc_equipment`
13. `orders_list_authenticated`
14. `rentals_list_authenticated`
15. `chat_conversations_list`
16. `storage_signed_metadata_read`

*(Plus the 3 `test_k6_profile_execution` checks for `baseline_100vu`, `stress_200vu`, and `extended_500vu` → `3 × 17 = 51` tests executed and passed.)*

---

## 4. Prior Diagnostic Run & QA Fix

- **Run `51359004522` (`5db5dad`):** Safety stop halted after just `5` requests (`0` `429`s, `0` `5xx`s) due to mismatched PostgREST column selections in `shilphub_high_load.js` (`equipment`, `jobs`, `materials`, `worker_profiles`).
- **Fix (`802a978`):** Aligned all query columns with `supabase/migrations/20261220000002_core_tables.sql`. Re-ran as **`51360443063`** → **100% PASS**.

---

## 5. Artifacts, Cost & Safety

- **Cost:** **\$0.00** (Supabase Free Plan & GitHub Actions free Linux runner minutes).
- **All 7 workflows validated (`YAML_OK`)** and **`20/20`** framework safety regression tests passed.
- **Regenerated reports (`qa_automation/reports/consolidated/`):** 8 Excel workbooks, 5 HTML dashboards, `execution-results.json`, `run_history.json`, `junit-results.xml`, 8 Markdown reports, and 9-file sanitized public bundle (`public_pages_staging/`, including `.nojekyll`).
- **Public dashboard publishing:** Disabled (`publish_to_public=false`).
- **Production safety:** Production website (`012cb94e`), production Supabase (`nrjjzfsuajsxcfmxddor`), Android `v1.0.0+1`, signing keys, and existing app UI remain **untouched**.
- **Merge status:** PR opened for human review; **not** merged automatically.
