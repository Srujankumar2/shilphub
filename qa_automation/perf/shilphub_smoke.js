import http from 'k6/http';
import { check, sleep } from 'k6';

// Configurable staging-only Grafana k6 script.
// NEVER target production, OpenStreetMap public tiles, GitHub Releases, or OpenRouteService public endpoints.
// Usage:
//   k6 run -e STAGING_URL=https://apmdfqjbyujecrvvyvco.supabase.co -e PUBLISHABLE_KEY=<pub_key> -e PROFILE=smoke qa_automation/perf/shilphub_smoke.js

const STAGING_URL = __ENV.STAGING_URL || '';
const PUBLISHABLE_KEY = __ENV.PUBLISHABLE_KEY || '';
const PROFILE = __ENV.PROFILE || 'smoke';

if (!STAGING_URL.includes('apmdfqjbyujecrvvyvco')) {
  throw new Error('ABORT: k6 script only permits staging project apmdfqjbyujecrvvyvco.');
}
if (STAGING_URL.includes('nrjjzfsuajsxcfmxddor')) {
  throw new Error('ABORT: Production project ref detected in k6 target!');
}

const PROFILES = {
  smoke: { vus: 2, duration: '20s' },
  low: { vus: 10, duration: '60s' },
  baseline: { vus: 100, duration: '3m' },
  stress: { vus: 200, duration: '3m' },
  extended: { vus: 500, duration: '5m' },
};

const selected = PROFILES[PROFILE] || PROFILES.smoke;

export const options = {
  vus: selected.vus,
  duration: selected.duration,
  thresholds: {
    http_req_failed: ['rate<0.02'],
    http_req_duration: ['p(95)<1500', 'p(99)<3000'],
  },
};

export default function () {
  const res = http.get(`${STAGING_URL}/rest/v1/materials?select=id&limit=5`, {
    headers: {
      apikey: PUBLISHABLE_KEY,
      'User-Agent': 'ShilpHub-k6-Staging/1.0',
    },
  });
  check(res, {
    'status is 200': (r) => r.status === 200,
    'latency < 1500ms': (r) => r.timings.duration < 1500,
  });
  sleep(1);
}
