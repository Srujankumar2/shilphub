import http from 'k6/http';
import { check, sleep } from 'k6';
import { Counter, Rate, Trend } from 'k6/metrics';

// Controlled, bounded, multi-scenario Grafana k6 script for ShilpHub STAGING ONLY.
// NEVER targets production, legacy, OpenStreetMap, OpenRouteService, or external public services.

const STAGING_URL = (__ENV.STAGING_URL || '').replace(/\/+$/, '');
const PUBLISHABLE_KEY = __ENV.PUBLISHABLE_KEY || '';
const PROFILE = __ENV.PROFILE || 'ramp_10vu';
const CONTRACTOR_EMAIL = __ENV.CONTRACTOR_EMAIL || '';
const CONTRACTOR_PASSWORD = __ENV.CONTRACTOR_PASSWORD || '';

if (!STAGING_URL.includes('apmdfqjbyujecrvvyvco')) {
  throw new Error('ABORT: k6 high-load script only permits staging project apmdfqjbyujecrvvyvco.');
}
if (STAGING_URL.includes('nrjjzfsuajsxcfmxddor')) {
  throw new Error('ABORT: Production project ref detected in k6 target!');
}
if (STAGING_URL.includes('vzqwwravnqtcysnuucvl')) {
  throw new Error('ABORT: Legacy project ref detected in k6 target!');
}

// Approved shortened bounded staged profiles (max cumulative budget <= 40,000 requests).
const PROFILES = {
  ramp_10vu:      { stages: [{ duration: '10s', target: 10 },  { duration: '15s', target: 10 },  { duration: '5s',  target: 0 }] },
  ramp_25vu:      { stages: [{ duration: '10s', target: 25 },  { duration: '15s', target: 25 },  { duration: '5s',  target: 0 }] },
  ramp_50vu:      { stages: [{ duration: '10s', target: 50 },  { duration: '15s', target: 50 },  { duration: '5s',  target: 0 }] },
  baseline_100vu: { stages: [{ duration: '10s', target: 100 }, { duration: '20s', target: 100 }, { duration: '10s', target: 0 }] },
  stress_200vu:   { stages: [{ duration: '15s', target: 200 }, { duration: '20s', target: 200 }, { duration: '10s', target: 0 }] },
  extended_500vu: { stages: [{ duration: '20s', target: 500 }, { duration: '20s', target: 500 }, { duration: '10s', target: 0 }] },
};

const selected = PROFILES[PROFILE];
if (!selected) {
  throw new Error(`ABORT: Unknown profile '${PROFILE}'. Allowed: ${Object.keys(PROFILES).join(', ')}`);
}

const SCENARIO_NAMES = [
  'auth_login_throughput',
  'auth_refresh_throughput',
  'marketplace_browse_materials',
  'marketplace_browse_equipment',
  'marketplace_browse_jobs',
  'marketplace_browse_workers',
  'search_filter_category',
  'search_filter_price_range',
  'geo_nearby_rpc_workers',
  'geo_nearby_rpc_jobs',
  'geo_nearby_rpc_materials',
  'geo_nearby_rpc_equipment',
  'orders_list_authenticated',
  'rentals_list_authenticated',
  'chat_conversations_list',
  'storage_signed_metadata_read',
];

const READ_SCENARIOS = SCENARIO_NAMES.slice(2); // 14 non-auth scenarios exercised across VUs

const scnDur = {};
const scnErr = {};
const scnCnt = {};
for (const name of SCENARIO_NAMES) {
  scnDur[name] = new Trend(`scn_${name}_dur`, true);
  scnErr[name] = new Rate(`scn_${name}_err`);
  scnCnt[name] = new Counter(`scn_${name}_count`);
}

const http429Count = new Counter('http_429_count');
const http5xxCount = new Counter('http_5xx_count');

export const options = {
  stages: selected.stages,
  thresholds: {
    http_req_failed: [{ threshold: 'rate<0.02', abortOnFail: true }],
    http_req_duration: ['p(50)<500', 'p(95)<1500', 'p(99)<3000'],
  },
  // Use slightly longer timeout only for socket hang safety; latency thresholds remain strict.
  summaryTrendStats: ['min', 'avg', 'med', 'p(90)', 'p(95)', 'p(99)', 'max', 'count'],
  noConnectionReuse: false,
  userAgent: 'ShilpHub-k6-Staging/1.0',
};

function record(name, res, expectedOk) {
  scnDur[name].add(res.timings.duration);
  scnCnt[name].add(1);
  scnErr[name].add(expectedOk ? 0 : 1);
  if (res.status === 429) http429Count.add(1);
  if (res.status >= 500) http5xxCount.add(1);
}

function baseHeaders(token) {
  const h = {
    apikey: PUBLISHABLE_KEY,
    'Content-Type': 'application/json',
    'User-Agent': 'ShilpHub-k6-Staging/1.0',
  };
  if (token) {
    h.Authorization = `Bearer ${token}`;
  }
  return h;
}

export function setup() {
  // Bounded authentication probes executed ONCE per profile in setup() to respect GoTrue rate limits.
  // Clearly labeled as bounded auth probes — NOT high-concurrency password-grant floods.
  if (!CONTRACTOR_EMAIL || !CONTRACTOR_PASSWORD) {
    return { token: '', refreshToken: '', authReady: false };
  }
  const loginRes = http.post(
    `${STAGING_URL}/auth/v1/token?grant_type=password`,
    JSON.stringify({ email: CONTRACTOR_EMAIL, password: CONTRACTOR_PASSWORD }),
    { headers: baseHeaders(null), tags: { scenario: 'auth_login_throughput' } }
  );
  let token = '';
  let refreshToken = '';
  const loginOk = loginRes.status === 200;
  record('auth_login_throughput', loginRes, loginOk);
  if (loginOk) {
    try {
      const body = loginRes.json();
      token = body.access_token || '';
      refreshToken = body.refresh_token || '';
    } catch (_) {}
  }

  let refreshOk = false;
  if (refreshToken) {
    const refRes = http.post(
      `${STAGING_URL}/auth/v1/token?grant_type=refresh_token`,
      JSON.stringify({ refresh_token: refreshToken }),
      { headers: baseHeaders(null), tags: { scenario: 'auth_refresh_throughput' } }
    );
    refreshOk = refRes.status === 200;
    record('auth_refresh_throughput', refRes, refreshOk);
    if (refreshOk) {
      try {
        const body = refRes.json();
        token = body.access_token || token;
        refreshToken = body.refresh_token || refreshToken;
      } catch (_) {}
    }
  }
  return { token, refreshToken, authReady: Boolean(token), loginStatus: loginRes.status, refreshOk };
}

export default function (data) {
  // Distribute VUs evenly across the 14 non-auth scenarios (reusing setup() JWT for authenticated reads).
  const idx = (__VU + __ITER) % READ_SCENARIOS.length;
  const scenario = READ_SCENARIOS[idx];
  const anonH = baseHeaders(null);
  const authH = baseHeaders(data && data.token ? data.token : null);
  const tags = { scenario };
  let res;
  let ok = false;

  switch (scenario) {
    case 'marketplace_browse_materials':
      res = http.get(`${STAGING_URL}/rest/v1/materials?select=id,title,category,price_per_unit&limit=5`, { headers: anonH, tags });
      ok = res.status === 200;
      break;
    case 'marketplace_browse_equipment':
      res = http.get(`${STAGING_URL}/rest/v1/equipment?select=id,name,category,daily_rate&limit=5`, { headers: anonH, tags });
      ok = res.status === 200;
      break;
    case 'marketplace_browse_jobs':
      res = http.get(`${STAGING_URL}/rest/v1/jobs?select=id,title,category,budget_min&limit=5`, { headers: anonH, tags });
      ok = res.status === 200;
      break;
    case 'marketplace_browse_workers':
      res = http.get(`${STAGING_URL}/rest/v1/worker_profiles?select=user_id,trade,daily_rate&limit=5`, { headers: anonH, tags });
      ok = res.status === 200;
      break;
    case 'search_filter_category':
      res = http.get(`${STAGING_URL}/rest/v1/materials?select=id,title&category=eq.Cement&limit=5`, { headers: anonH, tags });
      ok = res.status === 200;
      break;
    case 'search_filter_price_range':
      res = http.get(`${STAGING_URL}/rest/v1/materials?select=id,title,price_per_unit&price_per_unit=gte.0&price_per_unit=lte.50000&limit=5`, { headers: anonH, tags });
      ok = res.status === 200;
      break;
    case 'geo_nearby_rpc_workers':
      res = http.post(`${STAGING_URL}/rest/v1/rpc/find_nearby_workers`, JSON.stringify({ p_lat: 18.5204, p_lng: 73.8567, p_radius_km: 25 }), { headers: authH, tags });
      ok = res.status === 200;
      break;
    case 'geo_nearby_rpc_jobs':
      res = http.post(`${STAGING_URL}/rest/v1/rpc/find_nearby_jobs`, JSON.stringify({ p_lat: 18.5204, p_lng: 73.8567, p_radius_km: 25 }), { headers: authH, tags });
      ok = res.status === 200;
      break;
    case 'geo_nearby_rpc_materials':
      res = http.post(`${STAGING_URL}/rest/v1/rpc/find_nearby_materials`, JSON.stringify({ p_lat: 18.5204, p_lng: 73.8567, p_radius_km: 25 }), { headers: authH, tags });
      ok = res.status === 200;
      break;
    case 'geo_nearby_rpc_equipment':
      res = http.post(`${STAGING_URL}/rest/v1/rpc/find_nearby_equipment`, JSON.stringify({ p_lat: 18.5204, p_lng: 73.8567, p_radius_km: 25 }), { headers: authH, tags });
      ok = res.status === 200;
      break;
    case 'orders_list_authenticated':
      res = http.get(`${STAGING_URL}/rest/v1/orders?select=id,status&limit=5`, { headers: authH, tags });
      ok = res.status === 200;
      break;
    case 'rentals_list_authenticated':
      res = http.get(`${STAGING_URL}/rest/v1/rentals?select=id,status&limit=5`, { headers: authH, tags });
      ok = res.status === 200;
      break;
    case 'chat_conversations_list':
      res = http.get(`${STAGING_URL}/rest/v1/conversations?select=id&limit=5`, { headers: authH, tags });
      ok = res.status === 200;
      break;
    case 'storage_signed_metadata_read':
      res = http.post(`${STAGING_URL}/storage/v1/object/list/material-images`, JSON.stringify({ prefix: '', limit: 5, offset: 0 }), { headers: authH, tags });
      ok = res.status >= 200 && res.status < 500;
      break;
  }

  if (res) {
    record(scenario, res, ok);
    check(res, { [`${scenario} ok`]: () => ok });
  }
  sleep(1);
}
