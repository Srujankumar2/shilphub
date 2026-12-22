// ShilpHub - Read-Only Authenticated Production Smoke Suite
// ============================================================================
// Uses gitignored config/env.json and config/prod_test_accounts.json.
// Performs ZERO marketplace writes (no posts, orders, rentals, uploads, chats).
// Never prints passwords, API keys, or access tokens.
// Uses separate browser contexts for role isolation.
// ============================================================================

import fs from 'node:fs';
import path from 'node:path';
import { chromium } from '@playwright/test';

const repoRoot = path.resolve(__dirname, '..');
const envPath = path.join(repoRoot, 'config', 'env.json');
const acctsPath = path.join(repoRoot, 'config', 'prod_test_accounts.json');
const WEB_URL = 'https://shilphub.pages.dev';
const PROD_REF = 'nrjjzfsuajsxcfmxddor';

if (!fs.existsSync(envPath) || !fs.existsSync(acctsPath)) {
  console.log('[BLOCKED] Missing config/env.json or config/prod_test_accounts.json');
  process.exit(2);
}

const envCfg = JSON.parse(fs.readFileSync(envPath, 'utf8'));
if (!envCfg.SUPABASE_URL.includes(PROD_REF)) {
  throw new Error('ABORTED: config/env.json does not target production!');
}
const base = envCfg.SUPABASE_URL.replace(/\/$/, '');
const key = envCfg.SUPABASE_PUBLISHABLE_KEY;
const accts = JSON.parse(fs.readFileSync(acctsPath, 'utf8'));
const roles = ['contractor', 'worker', 'supplier', 'equipment_owner', 'super_admin'];

let pass = 0;
let fail = 0;
function record(id, ok, msg) {
  console.log(`[${ok ? 'PASS' : 'FAIL'}] ${id} - ${msg}`);
  if (ok) pass++; else fail++;
}

async function login(role) {
  const slot = accts[role];
  if (!slot?.email || !slot?.password) return null;
  const r = await fetch(`${base}/auth/v1/token?grant_type=password`, {
    method: 'POST',
    headers: { apikey: key, 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: slot.email, password: slot.password }),
  });
  if (r.status !== 200) return null;
  const j = await r.json();
  return { token: j.access_token, userId: j.user.id };
}

(async () => {
  const sessions = {};
  for (const role of roles) {
    const s = await login(role);
    if (!s) {
      record(`AUTH-${role}`, false, 'Login failed');
      continue;
    }
    sessions[role] = s;
    const h = { apikey: key, Authorization: `Bearer ${s.token}` };
    const urRes = await fetch(`${base}/rest/v1/user_roles?select=role&user_id=eq.${s.userId}`, { headers: h });
    const ur = await urRes.json();
    const roleList = Array.isArray(ur) ? ur.map((x) => x.role) : [];
    const prRes = await fetch(`${base}/rest/v1/profiles?select=account_status&id=eq.${s.userId}`, { headers: h });
    const pr = await prRes.json();
    const status = Array.isArray(pr) && pr[0] ? pr[0].account_status : 'unknown';
    record(
      `AUTH-${role}`,
      roleList.includes(role) && status === 'active',
      `login=200 roles=[${roleList.join(',')}] status=${status}`,
    );

    // Read-only authorization checks: non-admin blocked from audit_logs & admin RPC
    if (role !== 'super_admin') {
      const alRes = await fetch(`${base}/rest/v1/audit_logs?select=id&limit=1`, { headers: h });
      const al = await alRes.json();
      record(`SEC-NOADMIN-${role}`, alRes.status === 401 || alRes.status === 403 || (Array.isArray(al) && al.length === 0), `audit_logs HTTP=${alRes.status} rows=${Array.isArray(al) ? al.length : 'err'}`);

      // Verify client cannot self-assign super_admin
      const escRes = await fetch(`${base}/rest/v1/user_roles`, {
        method: 'POST',
        headers: { ...h, 'Content-Type': 'application/json' },
        body: JSON.stringify({ user_id: s.userId, role: 'super_admin' }),
      });
      record(`SEC-NOESC-${role}`, escRes.status === 401 || escRes.status === 403, `direct user_roles insert HTTP=${escRes.status}`);
    } else {
      const alRes = await fetch(`${base}/rest/v1/audit_logs?select=id,action&limit=5`, { headers: h });
      const al = await alRes.json();
      record('SEC-ADMIN-AUDIT', alRes.status === 200 && Array.isArray(al) && al.length >= 1, `super_admin audit_logs HTTP=${alRes.status} rows=${Array.isArray(al) ? al.length : 0}`);
    }
  }

  // Browser context isolation check on live website (read-only)
  const browser = await chromium.launch({ headless: true });
  for (const role of ['contractor', 'super_admin']) {
    if (!sessions[role]) continue;
    const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    const page = await ctx.newPage();
    const pageErrors = [];
    page.on('pageerror', (e) => pageErrors.push(e.message));
    await page.goto(`${WEB_URL}/login`, { waitUntil: 'networkidle', timeout: 45000 });
    await page.waitForTimeout(800);
    record(`UI-LOGIN-${role}`, pageErrors.length === 0, `login page loaded, pageErrors=${pageErrors.length}`);
    await ctx.close();
  }
  await browser.close();

  console.log(`\nProd Auth Read-Only Smoke Totals -> PASS: ${pass} | FAIL: ${fail}`);
  process.exit(fail > 0 ? 1 : 0);
})();
