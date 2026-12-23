# ShilpHub — Manual Demonstration Checklist

Use this checklist for live demonstrations across `https://shilphub.pages.dev` (web) and the installed Android `v1.0.0+1` APK (`https://shilphub.pages.dev/download/`).

## A. Five User Roles
- [ ] **Contractor:** Sign in → browse workers, jobs, materials, equipment, suppliers → place test order/rental → verify access to `/orders` and `/rentals` → confirm `/admin` redirects to access denied.
- [ ] **Worker:** Sign in → view worker profile → browse jobs → verify job application flow → confirm `/admin` is denied.
- [ ] **Supplier:** Sign in → view supplier materials → verify image upload & listing edit → view incoming orders → confirm `/admin` is denied.
- [ ] **Equipment Owner:** Sign in → view equipment listings → verify image upload & rate display → view rental requests → confirm `/admin` is denied.
- [ ] **Super Admin:** Sign in → navigate to `/admin` (including cold reload) → confirm dashboard sections load (`overview`, `users`, `roles`, `audit-logs`, etc.) → confirm non-admin users cannot access audit logs.
- [ ] **Public Registration Guard:** Open `/register` → confirm **only** the 4 public roles appear (`Contractor`, `Worker`, `Supplier`, `Equipment Owner`); `Super Admin` is **not** selectable.

## B. Eight Core Marketplace Modules
- [ ] **Workers:** List renders, search/filter works, detail view opens, nearby location distance displays cleanly.
- [ ] **Jobs:** List renders, job detail opens, contractor post-job validation works, worker application works.
- [ ] **Materials:** Catalog renders, category & price-range filters work, product images load from Supabase Storage.
- [ ] **Suppliers:** Supplier directory renders safe public columns only (no private credentials/emails exposed).
- [ ] **Equipment:** Catalog renders, availability & rates display, equipment images load.
- [ ] **Rentals:** Anonymous users see sign-in prompt (no 401/403 console error); authenticated contractor/owner sees rental lifecycle.
- [ ] **Orders:** Anonymous users see sign-in prompt (no 401/403 console error); authenticated contractor/supplier sees order lifecycle.
- [ ] **Chat:** Anonymous users see sign-in prompt; authenticated users can open a direct user-to-user conversation and exchange messages.

## C. Two AI Features
- [ ] **AI Worker–Job Matching:** Open Jobs/Matching flow → confirm ranked worker/job matches appear with **explainable reasons** (skills, proximity, experience/availability).
- [ ] **AI Material & Supplier Recommendation:** Open Materials/Suppliers recommendation flow → confirm ranked material & supplier suggestions appear with **explainable reasons** (category, price, stock/availability, distance).

## D. Platform & Distribution Checks
- [ ] **Download Page & QR:** Open `/download` → verify permanent QR code renders, all 4 APK links + `SHA256SUMS.txt` download cleanly, and "Connecting Construction. Building Together." tagline is visible.
- [ ] **Responsive Layout & Theme:** Verify desktop (`1440×900`), tablet (`820×1024`), and mobile (`390×844`) viewports show zero horizontal overflow in both light and dark modes.
- [ ] **Public QA Dashboard:** Open `https://srujankumar2.github.io/shilphub-qa-reports/` → verify `1,228 / 1,228` passed, `0` failed, `0` skipped, and `100.00%` coverage.
