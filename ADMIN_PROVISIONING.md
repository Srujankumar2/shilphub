# ShilpHub — Secure Super Admin Provisioning Guide

ShilpHub **never** allows public registration or client-side assignment of the `super_admin` role:
- The Flutter registration screen (`UserRole.publicRoles`) offers only: `contractor`, `worker`, `supplier`, `equipment_owner`.
- `SupabaseAuthService.signUp()` rejects any non-public role before sending a request.
- PostgreSQL trigger `handle_new_auth_user()` silently downgrades rogue `super_admin` metadata to `contractor`.
- `public.user_roles` revokes all direct client `INSERT`/`UPDATE`/`DELETE` grants (`42501`).
- `isAdminAuthorizedProvider` ignores `ADMIN_UI_PREVIEW` whenever Supabase is initialized and checks both `user_roles` (`super_admin`) AND `profiles.account_status = 'active'`.

---

## Step 1 — Register Your Normal Account First

1. Register your own email on the ShilpHub website (or via **Supabase Dashboard → Authentication → Users → Add user** with **Auto Confirm User** checked).
2. Confirm your email address if email confirmation is enabled.
3. Verify your account can sign in normally as a regular user (`contractor` or chosen public role) and appears in `public.profiles`.

> **Never** hardcode passwords, tokens, or `service_role` keys inside Flutter source code, Git, or `.env.example` files.

---

## Step 2 — Manually Promote via Trusted Supabase SQL Editor

Open **Supabase Dashboard → SQL Editor → New query** (run on **`shilphub-staging`** `apmdfqjbyujecrvvyvco` during testing; repeat on production **only** after Phase 5 approval).

Replace `<YOUR_EMAIL>` with your registered email address:

```sql
DO $$
DECLARE
  v_user_id uuid;
BEGIN
  SELECT id INTO v_user_id
  FROM auth.users
  WHERE email = '<YOUR_EMAIL>';

  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'No auth.users account found for that email.';
  END IF;

  INSERT INTO public.user_roles (user_id, role, assigned_by)
  VALUES (v_user_id, 'super_admin', v_user_id)
  ON CONFLICT (user_id, role) DO NOTHING;

  INSERT INTO public.audit_logs (actor_id, action, target_type, target_id, summary)
  VALUES (
    v_user_id,
    'bootstrap_super_admin',
    'user_role',
    v_user_id::text,
    'Manual trusted Super Admin provisioning via SQL Editor'
  );
END $$;
```

---

## Step 3 — Verify Authorization

1. Sign out and sign back in on ShilpHub Web (so your session refreshes `public.user_roles`).
2. Confirm your Profile page displays:
   - Role badge: **`Super Admin`**
   - Status badge: **`Active`**
   - Button: **`Super Admin Panel`**
3. Confirm `/admin` opens the 17-section Super Admin console.
4. Confirm any non-admin user visiting `/admin` is redirected to `/admin/access-denied`.

---

## Step 4 — Ongoing Security Controls

- **Last active admin lock:** `admin_revoke_role()` and `admin_set_account_status()` acquire an advisory transaction lock (`shilphub_super_admin_guard`) and block removing or suspending the last active `super_admin`.
- **Suspended admins lose access immediately:** Both `public.is_super_admin()` in RLS and `ProfileModel.isActiveSuperAdmin` in Flutter require `account_status = 'active'`.
- **Subsequent admins:** Use the audited `public.admin_assign_role(target_user_id, 'super_admin')` RPC from an existing active `super_admin` session so every change is logged in `public.audit_logs`.
- **Never** set `ADMIN_UI_PREVIEW=true` in staging or production builds (it is already ignored whenever Supabase is initialized and hard-forced `false` when `APP_ENV=production`).
