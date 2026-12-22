# ShilpHub QA Test Execution Guide

## Master Runner Commands
```powershell
# Full staging suite (generates Excel, HTML, JSON, JUnit XML & Markdown reports)
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --env=staging --suite=all

# Fast smoke checks
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --env=staging --suite=smoke

# Safe read-only checks against live production website & release assets
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --env=prod_readonly --suite=web

# Individual domains
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --env=staging --suite=framework
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --env=staging --suite=mobile
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --env=staging --suite=backend
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --env=staging --suite=security
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --env=staging --suite=perf

# Collect only / Dry run / Report regeneration
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --collect-only
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --dry-run
qa_automation\.venv\Scripts\python.exe qa_automation\run_all_tests.py --report-only
```

## Safety Rules
- Never run `staging` mutations, adversarial probes, or `k6` load tests against `nrjjzfsuajsxcfmxddor` (production).
- High-load `k6` profiles (`100`, `200`, `500` VUs) require explicit approval before running.
- Never load test OpenStreetMap public tiles, GitHub Releases, or OpenRouteService public endpoints.
