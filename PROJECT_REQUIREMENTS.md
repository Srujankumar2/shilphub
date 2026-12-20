# ShilpHub — Approved Project Requirements

**Project Name:** ShilpHub  
**Former Name:** BuildConnect  
**Tagline:** Connecting Construction. Building Together.  
**Notice:** All future development tasks must read `PROJECT_REQUIREMENTS.md` and `PROJECT_STATUS.md` before modifying the project.

---

## 1. Shared Cross-Platform Architecture

- One Flutter project and one shared Dart codebase (`M:\Projects\shilphub`).
- Targets: **Flutter Web** (primary) and **Android** (secondary; SDK setup pending).
- One shared **Supabase** cloud backend per environment (`https://nrjjzfsuajsxcfmxddor.supabase.co` in dev):
  - Shared Authentication, PostgreSQL database, Cloud Storage, and Realtime.
  - Shared repositories, models, Riverpod providers, location/routing services, and AI recommendation services.
- Responsive layouts based on viewport width (`<600` mobile, `600–1023` tablet, `≥1024` desktop).
- No separate frontend projects or separate databases.

## 2. User Roles (5 Internal Roles)

| Role | DB Value (`snake_case`) | Public Registration |
| :--- | :--- | :--- |
| Contractor | `contractor` | Yes |
| Worker | `worker` | Yes |
| Supplier | `supplier` | Yes |
| Equipment Owner | `equipment_owner` | Yes |
| Super Admin | `super_admin` | **No** (trusted administrative provisioning only) |

- Ordinary users must never be able to assign themselves administrative privileges.
- Backend enforcement uses `user_roles` + Supabase Row Level Security (RLS).

## 3. Core Marketplace Modules (Exactly 8)

1. **Workers** — profiles, skills, experience, wages, location, availability, search/filter, details, contact.
2. **Jobs** — posting, search, details, required skills, salary, location, workers required, start date, duration, applications.
3. **Materials** — listings, categories, price, unit, `quantity` (available stock), supplier, location, images, CRUD.
4. **Suppliers** — discovery, profiles, available materials, location, contact.
5. **Equipment** — listings, categories, `rental_price`, `price_unit` (`hourly`/`daily`/`weekly`), availability, owner, location, images, CRUD.
6. **Rentals** — requests, start/end dates, duration, estimated amount, approval, status, history, conflict prevention.
7. **Orders** — material orders, order items, quantity, total amount, supplier, status, history.
8. **Chat** — direct user-to-user conversations, participants, history, Realtime messaging, unread indicators.

## 4. Super Admin Panel (17 Sections — Responsive Web & Mobile)

Protected under `/admin` and `/admin/:section` (redirecting unauthorized users to `/admin/access-denied`):

1. Dashboard overview (no fake production statistics)
2. User management
3. User profile inspection (read-only metadata; no passwords/tokens; no unrestricted impersonation)
4. Account verification
5. Account suspension and reactivation
6. Authorized role management (`user_roles`)
7. Worker management
8. Job management
9. Material management
10. Supplier management
11. Equipment management
12. Order management
13. Rental management
14. Reported content moderation (`reports`)
15. AI recommendation settings (strictly the 2 approved AI features)
16. Audit logs (`audit_logs` — no passwords/tokens)
17. Admin settings

Private user conversations must never have unrestricted exposure in the admin panel.

## 5. Location and Map Architecture (Next Phase Implementation)

Shared `LocationService` and `SavedAddressModel` prepared for:
- One-shot current GPS location (**no continuous GPS tracking**).
- Manual address selection & map pin selection.
- Saved delivery addresses & construction site addresses (`saved_addresses`).
- Nearby marketplace searches & distance-based filters (kilometres).
- Material order road distance & estimated road travel duration.
- Equipment rental road distance & estimated road travel duration.
- **View Map** option after placing an order and after booking equipment.
- Origin and destination markers.
- External map navigation.

## 6. AI Features (Exactly 2 — Phase 10)

1. **AI Worker–Job Matching** — integrated in **Workers** and **Jobs**; considers available location & distance.
2. **AI Material and Supplier Recommendation** — integrated in **Materials** and **Suppliers**; considers available location & distance.

## 7. Strictly Excluded Features

- AI Assistant / standalone chatbot
- Projects module
- CCTV monitoring
- Computer vision safety detection
- AI construction delay prediction
- AI construction cost estimation
- Continuous GPS tracking
- Unrestricted user impersonation
- Unrestricted admin access to private conversations

## 8. Planned Unified Database Schema (16 Tables — Not Yet Created)

1. `profiles`
2. `worker_profiles`
3. `jobs`
4. `job_applications`
5. `materials`
6. `equipment`
7. `orders`
8. `order_items`
9. `rentals`
10. `conversations`
11. `conversation_members`
12. `messages`
13. `user_roles`
14. `audit_logs`
15. `reports`
16. `saved_addresses`

## 9. Design System (Preserved)

- Primary Navy: `#0F172A`
- Construction Yellow: `#FACC15`
- Background: `#F8FAFC`
- Surface: `#FFFFFF`
- Primary Text: `#1E293B`
- Secondary Text: `#64748B`
