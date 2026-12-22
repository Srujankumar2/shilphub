// ShilpHub - Read-Only Authenticated Production Smoke Suite (v2)
// ============================================================================
// Uses gitignored config/env.json and config/prod_test_accounts.json.
// Performs ZERO database writes (no POST/PUT/PATCH/DELETE to tables or storage).
// Never prints passwords, emails, API keys, or access tokens.
// Reports sanitized HTTP status + PostgREST error codes on every failure.
// ============================================================================

import fs from 'node:fs';
import path from 'node:path';
import { chromium } from '@playwright/test';

const repoRoot = path.resolve(import.meta.dirname, '..');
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

function summarizeErr(bodyText) {
  try {
    const j = JSON.parse(bodyText);
    return `code=${j.code || 'none'} msg=${String(j.message || j.error || '').slice(0, 80)}`;
  } catch {
    return String(bodyText || '').slice(0, 80);
  }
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
  const payload = JSON.parse(Buffer.from(j.access_token.split('.')[1], 'base64url').toString('utf8'));
  const tokenOk =
    payload.role === 'authenticated' &&
    payload.aud === 'authenticated' &&
    payload.iss === `${base}/auth/v1` &&
    payload.sub === j.user.id &&
    payload.exp * 1000 > Date.now();
  return { token: j.access_token, userId: j.user.id, tokenOk };
}

(async () => {
  const sessions = {};
  for (const role of roles) {
    const s = await login(role);
    if (!s || !s.tokenOk) {
      record(`AUTH-${role}`, false, 'Login or JWT claim check failed');
      continue;
    }
    sessions[role] = s;
    const h = { apikey: key, Authorization: `Bearer ${s.token}` };

    const urRes = await fetch(`${base}/rest/v1/user_roles?select=role&user_id=eq.${s.userId}`, { headers: h });
    const urText = await urRes.text();
    const prRes = await fetch(`${base}/rest/v1/profiles?select=account_status&id=eq.${s.userId}`, { headers: h });
    const prText = await prRes.text();

    if (urRes.status !== 200 || prRes.status !== 200) {
      record(
        `AUTH-${role}`,
        false,
        `JWT=OK user_roles=HTTP ${urRes.status}(${summarizeErr(urText)}) profiles=HTTP ${prRes.status}(${summarizeErr(prText)})`,
      );
    } else {
      const ur = JSON.parse(urText);
      const pr = JSON.parse(prText);
      const roleList = Array.isArray(ur) ? ur.map((x) => x.role) : [];
      const status = Array.isArray(pr) && pr[0] ? pr[0].account_status : 'missing';
      record(
        `AUTH-${role}`,
        roleList.includes(role) && status === 'active',
        `JWT=OK roles=[${roleList.join(',')}] status=${status}`,
      );
    }

    // Read-only audit_logs isolation check (must be HTTP 200 + 0 rows for non-admins,
    // HTTP 200 + >=1 row for super_admin — NEVER falsely pass on HTTP 403/42501!)
    const alRes = await fetch(`${base}/rest/v1/audit_logs?select=id,action&limit=5`, { headers: h });
    const alText = await alRes.text();
    if (alRes.status !== 200) {
      const id = role === 'super_admin' ? 'SEC-ADMIN-AUDIT' : `SEC-NOADMIN-${role}`;
      record(id, false, `audit_logs HTTP=${alRes.status} (${summarizeErr(alText)}) — cannot verify RLS without SELECT grant`);
    } else {
      const al = JSON.parse(alText);
      if (role === 'super_admin') {
        record('SEC-ADMIN-AUDIT', Array.isArray(al) && al.length >= 1, `super_admin audit_logs HTTP=200 rows=${al.length}`);
      } else {
        record(`SEC-NOADMIN-${role}`, Array.isArray(al) && al.length === 0, `non-admin RLS filtered audit_logs HTTP=200 rows=${al.length}`);
      }
    }
  }

  // Positive control: safe public materials table read
  if (sessions.contractor) {
    const mr = await fetch(`${base}/rest/v1/materials?select=id&limit=1`, {
      headers: { apikey: key, Authorization: `Bearer ${sessions.contractor.token}` },
    });
    record('POS-PUBLIC-MATERIALS', mr.status === 200, `authenticated safe materials HTTP=${mr.status}`);
  }

  // Browser context check on live website (read-only)
  const browser = await chromium.launch({ headless: true });
  for (const role of ['contractor', 'super_admin']) {
    if (!sessions[role]) continue;
    const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
    const page = await ctx.newPage();
    const pageErrors = [];
    page.on('pageerror', (e) => pageErrors.push(e.message));
    await page.goto(`${WEB_URL}/login`, { waitUntil: 'networkidle', timeout: 45000 });
    await page.waitForTimeout(600);
    record(`UI-LOGIN-${role}`, pageErrors.length === 0, `login page loaded, pageErrors=${pageErrors.length}`);
    await ctx.close();
  }
  await browser.close();

  console.log(`\nProd Auth Read-Only Smoke Totals -> PASS: ${pass} | FAIL: ${fail}`);
  process.exit(fail > 0 ? 1 : 0);
})();
