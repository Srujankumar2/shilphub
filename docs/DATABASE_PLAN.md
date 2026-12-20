# ShilpHub — Unified Database & PostGIS Schema Plan

> **Planning document only.** Do NOT execute migrations until reviewed and approved in Phase 4.

## 1. Planned Tables (16 Total)

| # | Table | Geospatial Fields | Notes |
| :-: | :--- | :--- | :--- |
| 1 | `profiles` | `location`, `latitude`, `longitude`, `geo_point geography(Point,4326)` | User city/area; precise residential addresses NOT public |
| 2 | `worker_profiles` | `location`, `service_radius_km`, `latitude`, `longitude`, `geo_point` | Service area matching for jobs |
| 3 | `jobs` | `location`, `latitude`, `longitude`, `geo_point` | Construction site coordinates |
| 4 | `job_applications` | — | Links `jobs` & `worker_profiles` |
| 5 | `materials` | `location`, `warehouse_address`, `latitude`, `longitude`, `geo_point` | Stock column is strictly `quantity` |
| 6 | `equipment` | `location`, `yard_address`, `latitude`, `longitude`, `geo_point` | Rate columns strictly `rental_price`, `price_unit` (`hourly`/`daily`/`weekly`) |
| 7 | `orders` | **Immutable location snapshot** (see §3) | Plus `fulfillment_method` (`pickup`/`delivery`), `delivery_charge` |
| 8 | `order_items` | — | Line items referencing `materials` |
| 9 | `rentals` | **Immutable location snapshot** (see §3) | Plus `fulfillment_method`, `transportation_charge`, booking conflict check |
| 10 | `conversations` | — | Direct user-to-user messaging |
| 11 | `conversation_members` | — | Participant-based RLS |
| 12 | `messages` | — | Realtime chat messages |
| 13 | `user_roles` | — | Authoritative roles (`contractor`, `worker`, `supplier`, `equipment_owner`, `super_admin`) |
| 14 | `audit_logs` | — | Immutable log of sensitive admin actions (incl. operational address views) |
| 15 | `reports` | — | Content & account moderation queue |
| 16 | `saved_addresses` | `label`, `address_type` (`delivery`/`construction_site`), `formatted_address`, `city`, `latitude`, `longitude`, `geo_point`, `is_default` | Strictly private to owning user (`auth.uid() = user_id`) |

## 2. Coordinate Validation & PostGIS Indexes

Enable extension once approved:
```sql
CREATE EXTENSION IF NOT EXISTS postgis;
```

Validation constraints on every table storing coordinates:
```sql
CHECK (latitude IS NULL OR (latitude >= -90 AND latitude <= 90)),
CHECK (longitude IS NULL OR (longitude >= -180 AND longitude <= 180))
```

Spatial `GIST` indexes for fast nearby searches:
- `idx_worker_profiles_geo ON worker_profiles USING GIST (geo_point);`
- `idx_jobs_geo ON jobs USING GIST (geo_point);`
- `idx_materials_geo ON materials USING GIST (geo_point);`
- `idx_equipment_geo ON equipment USING GIST (geo_point);`
- `idx_profiles_geo ON profiles USING GIST (geo_point);`

## 3. Immutable Order & Rental Location Snapshots

Both `orders` and `rentals` store immutable point-in-time columns captured at placement/booking:
- `origin_address text`
- `origin_latitude double precision`
- `origin_longitude double precision`
- `destination_address text`
- `destination_latitude double precision`
- `destination_longitude double precision`
- `road_distance_km numeric(10,2)` *(nullable; set only by verified routing provider)*
- `estimated_duration_minutes integer` *(nullable; set only by verified routing provider)*
- `route_calculated_at timestamptz`
- `fulfillment_method text CHECK (fulfillment_method IN ('pickup', 'delivery'))`

## 4. Planned Nearby Search Functions (PostGIS RPC)

- `find_nearby_workers(p_lat, p_lng, p_radius_km, p_skill)`
- `find_nearby_jobs(p_lat, p_lng, p_radius_km, p_skill)`
- `find_nearby_materials(p_lat, p_lng, p_radius_km, p_category)`
- `find_nearby_equipment(p_lat, p_lng, p_radius_km, p_category)`

All functions return `distance_km` computed via `ST_Distance(geo_point, ST_SetSRID(ST_MakePoint(p_lng, p_lat), 4326)::geography) / 1000.0` (clearly marked as straight-line distance until road routing is called).

## 5. Privacy & Security Rules

- No continuous background GPS tracking table exists.
- Precise `saved_addresses` are visible ONLY to their owner (`auth.uid() = user_id`).
- Exact transaction origin/destination snapshots are visible ONLY to authorized participants (buyer/supplier or renter/equipment owner) and `super_admin` for legitimate operational purposes (audited in `audit_logs`).
- Public marketplace queries return city/area-level labels or approximate coordinates.
- Routing/geocoding API keys (e.g. OpenRouteService) stay strictly inside Supabase Edge Functions.
