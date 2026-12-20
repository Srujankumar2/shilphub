# ShilpHub — Final Row Level Security Policies & Role Matrix

*(Applies after running migrations `001` → `007` sequentially.)*

## 1. Role Permission Matrix (5 Internal Roles)

| Resource | Anon | Contractor | Worker | Supplier | Equip. Owner | Active Super Admin |
| :--- | :-: | :-: | :-: | :-: | :-: | :-: |
| `get_marketplace_profiles()` | Safe cols | Safe cols | Safe cols | Safe cols | Safe cols | Safe cols |
| `profiles` | — | Own (active edit) | Own (active edit) | Own (active edit) | Own (active edit) | Audited RPCs only |
| `user_roles` | — | Read own | Read own | Read own | Read own | Audited RPCs (last-admin locked) |
| `worker_profiles` | Safe cols* | Safe cols* | Own (active) | Safe cols* | Safe cols* | Moderate |
| `jobs` | Safe cols* | Own (active) | Safe cols* | Safe cols* | Safe cols* | Moderate |
| `job_applications` | — | Own jobs' (status) | Insert `pending`/read own | — | — | Read/moderate |
| `materials` | Safe cols* | Safe cols* | Safe cols* | Own (active) | Safe cols* | Moderate |
| `equipment` | Safe cols* | Safe cols* | Safe cols* | Safe cols* | Own (active) | Moderate |
| `orders` / `order_items` | — | RPC + participant read | RPC + participant read | RPC + participant read | RPC + participant read | Operational read + audited RPC |
| `rentals` | — | RPC + participant read | RPC + participant read | RPC + participant read | RPC + participant read | Operational read + audited RPC |
| `conversations` / `messages` | — | Member via RPC | Member via RPC | Member via RPC | Member via RPC | **Member only (no blanket read)** |
| `saved_addresses` | — | Own (active write) | Own (active write) | Own (active write) | Own (active write) | Own only |
| `reports` | — | Insert `open`/read own | Insert `open`/read own | Insert `open`/read own | Insert `open`/read own | Read & resolve |
| `audit_logs` | — | — | — | — | — | Read-only (auto-written by RPCs) |

*\*Exact `warehouse_address`, `yard_address`, `latitude`, `longitude`, and `geo_point` are revoked from `anon` & `authenticated`; public discovery uses rounded `approx_*` (~1.1 km). Suspended `super_admin` accounts are immediately locked out of every privileged action.*

---

## 2. Exposed RPC Inventory

- **Public/Anon + Authenticated:** `get_marketplace_profiles`, `find_nearby_workers`, `find_nearby_jobs`, `find_nearby_materials`, `find_nearby_equipment`
- **Authenticated only:** `get_or_create_direct_conversation`, `mark_conversation_read`, `place_material_order`, `update_order_status`, `request_equipment_rental`, `update_rental_status`, `get_listing_exact_address`, `admin_assign_role`, `admin_revoke_role`, `admin_set_account_status`, `admin_set_verification`
- **Revoked from all client roles:** `handle_new_auth_user`, `log_admin_event`
