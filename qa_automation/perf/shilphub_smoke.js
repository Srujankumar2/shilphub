import http from 'k6/http';
import { check, sleep } from 'k6';

// Configurable staging-only Grafana k6 script supporting smoke, low, baseline, stress, spike, endurance, extended.
// NEVER target production, OpenStreetMap public tiles, GitHub Releases, or OpenRouteService public endpoints.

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
  smoke: { stages: [{ duration: '15s', target: 2 }, { duration: '10s', target: 0 }] },
  low: { stages: [{ duration: '20s', target: 10 }, { duration: '40s', target: 10 }, { duration: '15s', target: 0 }] },
  baseline: { stages: [{ duration: '30s', target: 100 }, { duration: '2m', target: 100 }, { duration: '30s', target: 0 }] },
  stress: { stages: [{ duration: '30s', target: 200 }, { duration: '2m', target: 200 }, { duration: '30s', target: 0 }] },
  spike: { stages: [{ duration: '10s', target: 5 }, { duration: '15s', target: 50 }, { duration: '30s', target: 5 }, { duration: '10s', target: 0 }] },
  endurance: { stages: [{ duration: '30s', target: 10 }, { duration: '10m', target: 10 }, { duration: '30s', target: 0 }] },
  extended: { stages: [{ duration: '1m', target: 500 }, { duration: '3m', target: 500 }, { duration: '1m', target: 0 }] },
};

const selected = PROFILES[PROFILE] || PROFILES.smoke;

export const options = {
  stages: selected.stages,
  thresholds: {
    http_req_failed: [{ threshold: 'rate<0.02', abortOnFail: true }],
    http_req_duration: ['p(50)<500', 'p(95)<1500', 'p(99)<3000'],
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
