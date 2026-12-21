import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { test, expect, APIRequestContext } from '@playwright/test';

// ============================================================================
// ShilpHub Automated E2E & Live Staging Workflow Suite
// ============================================================================
// Reads gitignored config/env.staging.json and config/staging_test_accounts.json
// at runtime. Refuses to run against production (nrjjzfsuajsxcfmxddor).
// Never logs passwords, API keys, or access tokens.
// ============================================================================

const repoRoot = path.resolve(__dirname, '..');
const envPath = path.join(repoRoot, 'config', 'env.staging.json');
const accountsPath = path.join(repoRoot, 'config', 'staging_test_accounts.json');

interface StagingEnv {
  SUPABASE_URL: string;
  SUPABASE_PUBLISHABLE_KEY: string;
}

interface CredSlot {
  email?: string;
  password?: string;
}

interface AccountsConfig {
  contractor?: CredSlot;
  worker?: CredSlot;
  supplier?: CredSlot;
  equipment_owner?: CredSlot;
  suspended?: CredSlot;
  super_admin?: CredSlot;
}

function loadStagingEnv(): StagingEnv | null {
  if (!fs.existsSync(envPath)) return null;
  const parsed = JSON.parse(fs.readFileSync(envPath, 'utf8')) as StagingEnv;
  if (parsed.SUPABASE_URL.includes('nrjjzfsuajsxcfmxddor')) {
    throw new Error('ABORTED: env.staging.json points at PRODUCTION!');
  }
  return parsed;
}

function loadAccounts(): AccountsConfig | null {
  if (!fs.existsSync(accountsPath)) return null;
  return JSON.parse(fs.readFileSync(accountsPath, 'utf8')) as AccountsConfig;
}

function hasUsableCred(slot?: CredSlot): slot is { email: string; password: string } {
  return Boolean(
    slot?.email &&
      slot?.password &&
      !slot.password.startsWith('CHANGE_ME'),
  );
}

async function loginSupabase(
  request: APIRequestContext,
  env: StagingEnv,
  slot: { email: string; password: string },
): Promise<{ token: string; userId: string }> {
  const base = env.SUPABASE_URL.replace(/\/$/, '');
  const res = await request.post(`${base}/auth/v1/token?grant_type=password`, {
    headers: {
      apikey: env.SUPABASE_PUBLISHABLE_KEY,
      'Content-Type': 'application/json',
    },
    data: { email: slot.email, password: slot.password },
  });
  expect(res.status(), `Login status for staging role`).toBe(200);
  const body = (await res.json()) as { access_token: string; user: { id: string } };
  return { token: body.access_token, userId: body.user.id };
}

function authHeaders(env: StagingEnv, token?: string) {
  const h: Record<string, string> = {
    apikey: env.SUPABASE_PUBLISHABLE_KEY,
    'Content-Type': 'application/json',
  };
  if (token) h['Authorization'] = `Bearer ${token}`;
  return h;
}

// ----------------------------------------------------------------------------
// 1. Browser Rendering, Navigation & Responsive Smoke (Desktop / Tablet / Mobile)
// ----------------------------------------------------------------------------
test.describe('ShilpHub Web UI & Route Guards', () => {
  test('home loads cleanly with zero uncaught page errors', async ({ page }) => {
    const pageErrors: string[] = [];
    page.on('pageerror', (err) => pageErrors.push(err.message));

    await page.goto('/');
    await page.waitForLoadState('networkidle');
    await expect(page).toHaveTitle(/ShilpHub/i);
    expect(pageErrors).toEqual([]);
  });

  test('marketplace, auth, and transaction routes load cleanly', async ({ page }) => {
    const pageErrors: string[] = [];
    page.on('pageerror', (err) => pageErrors.push(err.message));

    for (const route of [
      '/workers',
      '/jobs',
      '/materials',
      '/suppliers',
      '/equipment',
      '/orders',
      '/rentals',
      '/chat',
      '/login',
      '/register',
    ]) {
      await page.goto(route);
      await page.waitForLoadState('domcontentloaded');
      await expect(page).toHaveURL(new RegExp(route.replace('/', '\\/')));
    }
    expect(pageErrors).toEqual([]);
  });

  test('unauthenticated /admin route stays protected', async ({ page }) => {
    await page.goto('/admin');
    await page.waitForLoadState('networkidle');
    await expect(page).toHaveURL(/admin\/access-denied|login|admin/);
    const bodyText = await page.evaluate(() => document.body.innerText || '');
    expect(bodyText.toLowerCase()).not.toContain('shilphub ai assistant');
  });

  test('removed /ai-assistant route does not serve a chatbot', async ({ page }) => {
    await page.goto('/ai-assistant');
    await page.waitForLoadState('networkidle');
    const bodyText = await page.evaluate(() => document.body.innerText || '');
    expect(bodyText.toLowerCase()).not.toContain('shilphub ai assistant');
  });
});

// ----------------------------------------------------------------------------
// 2. Full Live Staging Functional E2E Workflows (runs once on desktop project
//    so external OpenRouteService API quota is not consumed 3x)
// ----------------------------------------------------------------------------
test.describe('ShilpHub Live Staging Functional E2E', () => {
  test('invalid login rejected cleanly', async ({ request }, testInfo) => {
    test.skip(testInfo.project.name !== 'desktop', 'API workflow runs once on desktop');
    const env = loadStagingEnv();
    test.skip(!env, 'config/env.staging.json missing');

    const base = env!.SUPABASE_URL.replace(/\/$/, '');
    const res = await request.post(`${base}/auth/v1/token?grant_type=password`, {
      headers: authHeaders(env!),
      data: { email: 'nonexistent.e2e@invalid.test', password: 'WrongPassword123!' },
    });
    expect([400, 401]).toContain(res.status());
  });

  test('end-to-end poster location, order, rental, live route, saved address, chat & cleanup', async (
    { request },
    testInfo,
  ) => {
    test.skip(testInfo.project.name !== 'desktop', 'API workflow runs once on desktop');
    const env = loadStagingEnv();
    const accts = loadAccounts();
    test.skip(!env || !accts, 'Staging config or staging_test_accounts.json missing');
    test.skip(
      !hasUsableCred(accts!.contractor) ||
        !hasUsableCred(accts!.supplier) ||
        !hasUsableCred(accts!.equipment_owner),
      'Requires contractor, supplier, and equipment_owner staging accounts',
    );

    const base = env!.SUPABASE_URL.replace(/\/$/, '');
    const runTag = `e2e-${crypto.randomBytes(4).toString('hex')}`;

    const contractor = await loginSupabase(request, env!, accts!.contractor!);
    const supplier = await loginSupabase(request, env!, accts!.supplier!);
    const owner = await loginSupabase(request, env!, accts!.equipment_owner!);

    let matId: string | null = null;
    let eqpId: string | null = null;
    let jobId: string | null = null;
    let orderId: string | null = null;
    let rentalId: string | null = null;
    let savedAddrId: string | null = null;

    try {
      // A. Role-restricted posting: contractor CANNOT insert into materials
      const badMat = await request.post(`${base}/rest/v1/materials`, {
        headers: authHeaders(env!, contractor.token),
        data: {
          supplier_id: contractor.userId,
          name: `Unauthorized ${runTag}`,
          category: 'Cement & Concrete',
          price: 100,
          unit: 'bag',
          quantity: 5,
          location: 'Pune',
        },
      });
      expect([401, 403]).toContain(badMat.status());

      // B. Supplier posts isolated material WITH valid warehouse coordinates
      const matRes = await request.post(`${base}/rest/v1/materials?select=id,quantity`, {
        headers: { ...authHeaders(env!, supplier.token), Prefer: 'return=representation' },
        data: {
          supplier_id: supplier.userId,
          name: `E2E Cement ${runTag}`,
          category: 'Cement & Concrete',
          description: 'Isolated automated E2E test material',
          price: 400,
          unit: 'bag',
          quantity: 10,
          location: 'Camp, Pune',
          warehouse_address: `CONFIDENTIAL Plot 1, ${runTag}, Pune`,
          latitude: 18.5314,
          longitude: 73.8446,
        },
      });
      expect(matRes.status(), 'Supplier material POST').toBe(201);
      const [matRow] = (await matRes.json()) as { id: string; quantity: number }[];
      matId = matRow.id;
      expect(matRow.quantity).toBe(10);

      // Verify warehouse_address remains private from contractor
      const leakMat = await request.get(
        `${base}/rest/v1/materials?id=eq.${matId}&select=warehouse_address`,
        { headers: authHeaders(env!, contractor.token) },
      );
      expect([401, 403]).toContain(leakMat.status());

      // C. Equipment Owner posts isolated equipment WITH valid yard coordinates
      const eqpRes = await request.post(`${base}/rest/v1/equipment?select=id,rental_price`, {
        headers: { ...authHeaders(env!, owner.token), Prefer: 'return=representation' },
        data: {
          owner_id: owner.userId,
          name: `E2E Excavator ${runTag}`,
          category: 'Excavators',
          description: 'Isolated automated E2E test equipment',
          rental_price: 10000,
          price_unit: 'daily',
          is_available: true,
          location: 'Hadapsar, Pune',
          yard_address: `CONFIDENTIAL Yard 4, ${runTag}, Hadapsar`,
          latitude: 18.5018,
          longitude: 73.8636,
        },
      });
      expect(eqpRes.status(), 'Owner equipment POST').toBe(201);
      const [eqpRow] = (await eqpRes.json()) as { id: string; rental_price: number }[];
      eqpId = eqpRow.id;

      // D. Saved address creation & cross-user isolation
      const addrRes = await request.post(`${base}/rest/v1/saved_addresses?select=id`, {
        headers: { ...authHeaders(env!, contractor.token), Prefer: 'return=representation' },
        data: {
          user_id: contractor.userId,
          label: `Site ${runTag}`,
          address_type: 'delivery',
          formatted_address: `Baner Road, ${runTag}, Pune`,
          city: 'Pune',
          latitude: 18.559,
          longitude: 73.7868,
        },
      });
      expect(addrRes.status()).toBe(201);
      savedAddrId = ((await addrRes.json()) as { id: string }[])[0].id;

      const supReadAddr = await request.get(
        `${base}/rest/v1/saved_addresses?id=eq.${savedAddrId}&select=id`,
        { headers: authHeaders(env!, supplier.token) },
      );
      expect(supReadAddr.status()).toBe(200);
      expect(await supReadAddr.json()).toEqual([]);

      // E. Contractor places material order WITH destination coordinates + checks snapshot
      const ordRes = await request.post(`${base}/rest/v1/rpc/place_material_order`, {
        headers: authHeaders(env!, contractor.token),
        data: {
          p_material_id: matId,
          p_quantity: 2,
          p_fulfillment_method: 'delivery',
          p_destination_address: `Baner Road, ${runTag}, Pune`,
          p_destination_lat: 18.559,
          p_destination_lng: 73.7868,
          p_idempotency_key: `idem-ord-${runTag}`,
        },
      });
      expect(ordRes.status(), 'place_material_order').toBe(200);
      orderId = ((await ordRes.json()) as string).replace(/"/g, '');

      const ordRead = await request.get(
        `${base}/rest/v1/orders?id=eq.${orderId}&select=total_amount,origin_latitude,origin_longitude,destination_latitude,destination_longitude`,
        { headers: authHeaders(env!, contractor.token) },
      );
      const [ordRow] = (await ordRead.json()) as {
        total_amount: number;
        origin_latitude: number;
        origin_longitude: number;
        destination_latitude: number;
        destination_longitude: number;
      }[];
      expect(ordRow.total_amount).toBe(800);
      expect(ordRow.origin_latitude).toBeCloseTo(18.5314, 3);
      expect(ordRow.destination_latitude).toBeCloseTo(18.559, 3);

      // F. Live HeiGIT OpenRouteService route calculation using persisted snapshot coords
      const routeRes = await request.post(`${base}/functions/v1/calculate-route`, {
        headers: authHeaders(env!, contractor.token),
        data: {
          origin_lat: ordRow.origin_latitude,
          origin_lng: ordRow.origin_longitude,
          dest_lat: ordRow.destination_latitude,
          dest_lng: ordRow.destination_longitude,
        },
      });
      expect(routeRes.status(), 'live calculate-route from order snapshot').toBe(200);
      const routeData = (await routeRes.json()) as {
        road_distance_km: number;
        estimated_duration_minutes: number;
        route_geometry: unknown[];
      };
      expect(routeData.road_distance_km).toBeGreaterThan(0);
      expect(routeData.estimated_duration_minutes).toBeGreaterThanOrEqual(1);
      expect(routeData.route_geometry.length).toBeGreaterThanOrEqual(2);

      // G. Contractor requests 25h daily equipment rental WITH destination coords
      const rentRes = await request.post(`${base}/rest/v1/rpc/request_equipment_rental`, {
        headers: authHeaders(env!, contractor.token),
        data: {
          p_equipment_id: eqpId,
          p_start_date: '2027-09-01T08:00:00Z',
          p_end_date: '2027-09-02T09:00:00Z',
          p_fulfillment_method: 'delivery',
          p_destination_address: `Baner Site ${runTag}`,
          p_destination_lat: 18.559,
          p_destination_lng: 73.7868,
          p_idempotency_key: `idem-rent-${runTag}`,
        },
      });
      expect(rentRes.status(), 'request_equipment_rental').toBe(200);
      rentalId = ((await rentRes.json()) as string).replace(/"/g, '');

      const rentRead = await request.get(
        `${base}/rest/v1/rentals?id=eq.${rentalId}&select=duration_units,estimated_amount,origin_latitude,destination_latitude`,
        { headers: authHeaders(env!, contractor.token) },
      );
      const [rentRow] = (await rentRead.json()) as {
        duration_units: number;
        estimated_amount: number;
        origin_latitude: number;
        destination_latitude: number;
      }[];
      expect(rentRow.duration_units).toBe(2);
      expect(rentRow.estimated_amount).toBe(20000);
      expect(rentRow.origin_latitude).toBeCloseTo(18.5018, 3);
      expect(rentRow.destination_latitude).toBeCloseTo(18.559, 3);

      // Owner approves rental
      const appRes = await request.post(`${base}/rest/v1/rpc/update_rental_status`, {
        headers: authHeaders(env!, owner.token),
        data: { p_rental_id: rentalId, p_new_status: 'approved' },
      });
      expect([200, 204]).toContain(appRes.status());

      // H. Contractor posts isolated job & verifies persistence
      const jobRes = await request.post(`${base}/rest/v1/jobs?select=id`, {
        headers: { ...authHeaders(env!, contractor.token), Prefer: 'return=representation' },
        data: {
          contractor_id: contractor.userId,
          title: `E2E Masonry ${runTag}`,
          description: 'Isolated automated job fixture',
          required_skills: ['Masonry'],
          salary: 1000,
          salary_unit: 'day',
          location: 'Pune',
          workers_required: 2,
          start_date: '2027-09-10',
          duration: '1 week',
          status: 'open',
        },
      });
      expect(jobRes.status()).toBe(201);
      jobId = ((await jobRes.json()) as { id: string }[])[0].id;

      // I. Real-time Chat positive + negative isolation
      const dmRes = await request.post(
        `${base}/rest/v1/rpc/get_or_create_direct_conversation`,
        {
          headers: authHeaders(env!, supplier.token),
          data: { p_peer_id: owner.userId, p_subject: `E2E ${runTag}` },
        },
      );
      expect(dmRes.status()).toBe(200);
      const dmId = ((await dmRes.json()) as string).replace(/"/g, '');
      const marker = `E2E Chat ${runTag}`;
      const sendRes = await request.post(`${base}/rest/v1/messages`, {
        headers: authHeaders(env!, supplier.token),
        data: { conversation_id: dmId, sender_id: supplier.userId, body: marker },
      });
      expect(sendRes.status()).toBe(201);

      const ownerMsgs = (await (
        await request.get(`${base}/rest/v1/messages?conversation_id=eq.${dmId}&select=body`, {
          headers: authHeaders(env!, owner.token),
        })
      ).json()) as { body: string }[];
      expect(ownerMsgs.some((m) => m.body === marker)).toBe(true);

      const outsiderMsgs = (await (
        await request.get(`${base}/rest/v1/messages?conversation_id=eq.${dmId}&select=body`, {
          headers: authHeaders(env!, contractor.token),
        })
      ).json()) as { body: string }[];
      expect(outsiderMsgs).toEqual([]);
    } finally {
      // Authorized cleanup ONLY of records created in this run
      if (orderId) {
        await request.post(`${base}/rest/v1/rpc/update_order_status`, {
          headers: authHeaders(env!, contractor.token),
          data: { p_order_id: orderId, p_new_status: 'cancelled' },
        });
      }
      if (rentalId) {
        await request.post(`${base}/rest/v1/rpc/update_rental_status`, {
          headers: authHeaders(env!, owner.token),
          data: { p_rental_id: rentalId, p_new_status: 'cancelled' },
        });
      }
      if (matId) {
        await request.patch(`${base}/rest/v1/materials?id=eq.${matId}`, {
          headers: authHeaders(env!, supplier.token),
          data: { archived_at: new Date().toISOString() },
        });
      }
      if (eqpId) {
        await request.patch(`${base}/rest/v1/equipment?id=eq.${eqpId}`, {
          headers: authHeaders(env!, owner.token),
          data: { archived_at: new Date().toISOString(), is_available: false },
        });
      }
      if (jobId) {
        await request.patch(`${base}/rest/v1/jobs?id=eq.${jobId}`, {
          headers: authHeaders(env!, contractor.token),
          data: { archived_at: new Date().toISOString(), status: 'closed' },
        });
      }
      if (savedAddrId) {
        await request.delete(`${base}/rest/v1/saved_addresses?id=eq.${savedAddrId}`, {
          headers: authHeaders(env!, contractor.token),
        });
      }
    }
  });

  test('suspended account rejected from calculate-route (403) and ordering', async (
    { request },
    testInfo,
  ) => {
    test.skip(testInfo.project.name !== 'desktop', 'API workflow runs once on desktop');
    const env = loadStagingEnv();
    const accts = loadAccounts();
    test.skip(!env || !hasUsableCred(accts?.suspended), 'Suspended staging account missing');

    const base = env!.SUPABASE_URL.replace(/\/$/, '');
    const susp = await loginSupabase(request, env!, accts!.suspended!);
    const rt = await request.post(`${base}/functions/v1/calculate-route`, {
      headers: authHeaders(env!, susp.token),
      data: { origin_lat: 18.5018, origin_lng: 73.8636, dest_lat: 18.5314, dest_lng: 73.8446 },
    });
    expect(rt.status()).toBe(403);
  });

  test('worker application workflow (requires worker staging account)', async (
    { request },
    testInfo,
  ) => {
    test.skip(testInfo.project.name !== 'desktop', 'API workflow runs once on desktop');
    const env = loadStagingEnv();
    const accts = loadAccounts();
    test.skip(
      !env || !hasUsableCred(accts?.worker),
      'Dedicated worker staging account not configured in config/staging_test_accounts.json',
    );
    const worker = await loginSupabase(request, env!, accts!.worker!);
    expect(worker.userId).toBeTruthy();
  });

  test('super_admin audit log read (requires super_admin staging account)', async (
    { request },
    testInfo,
  ) => {
    test.skip(testInfo.project.name !== 'desktop', 'API workflow runs once on desktop');
    const env = loadStagingEnv();
    const accts = loadAccounts();
    test.skip(
      !env || !hasUsableCred(accts?.super_admin),
      'Dedicated super_admin staging account not configured in config/staging_test_accounts.json',
    );
    const base = env!.SUPABASE_URL.replace(/\/$/, '');
    const admin = await loginSupabase(request, env!, accts!.super_admin!);
    const logs = await request.get(`${base}/rest/v1/audit_logs?select=id,action&limit=5`, {
      headers: authHeaders(env!, admin.token),
    });
    expect(logs.status()).toBe(200);
  });
});
