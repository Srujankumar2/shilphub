# ShilpHub QA Framework Setup Guide

## Structure
```
qa_automation/
├── config/settings.py          # Environment loader, sanitizer & hard prod/legacy abort guards
├── core/
│   ├── inventory.py            # Code-verified routes, tables, RPCs, buckets & RTM
│   ├── result_models.py        # Structured TestResultRecord & explicit pass-rate formula
│   └── supabase_client.py      # Sanitized httpx Supabase Auth/REST/RPC/Storage/Edge client
├── pages/__init__.py           # Base POM + AndroidLoginPage + WebDownloadPage
├── perf/shilphub_smoke.js      # Configurable staging-only Grafana k6 script
├── reporting/report_generator.py # openpyxl, Jinja2 HTML, JSON, JUnit XML & Markdown engine
├── tests/
│   ├── test_framework_safety.py
│   ├── domain_a_mobile/test_mobile_appium.py
│   ├── domain_b_web/test_web_frontend.py
│   ├── domain_c_backend/test_backend_api.py
│   ├── domain_d_security/test_security_audit.py
│   └── domain_e_perf/test_performance_smoke.py
├── requirements.txt            # Pinned core dependencies
├── requirements-optional.txt   # Optional Appium / Selenium / Playwright dependencies
└── run_all_tests.py            # Master CLI runner
```

## Local Setup (Windows PowerShell)
```powershell
Set-Location M:\Projects\shilphub
python -m venv qa_automation\.venv
qa_automation\.venv\Scripts\python.exe -m pip install -r qa_automation\requirements.txt
```

## Required Local Config (Never Committed)
- `config/env.staging.json` — staging Supabase URL (`apmdfqjbyujecrvvyvco`) & publishable key.
- `config/staging_test_accounts.json` — staging test account credentials (`contractor`, `worker`, `supplier`, `equipment_owner`, `suspended`, `super_admin`).
- Staging mode **immediately aborts** if `nrjjzfsuajsxcfmxddor` (production), `vzqwwravnqtcysnuucvl` (legacy), or any `sb_secret_` key is detected.
