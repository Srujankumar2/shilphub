# ShilpHub QA Reporting Guide

Generated automatically by `qa_automation/reporting/report_generator.py` into `qa_automation/reports/latest/` (gitignored):

## Excel Workbooks (`openpyxl`)
- `Automation_Test_Report.xlsx` — complete execution log
- `Passed_Test_Cases.xlsx` — passed cases only
- `Failed_Test_Cases.xlsx` — failed/error cases only
- `Execution_Summary.xlsx` — metrics, run ID, commit, pass-rate formula
- `endpoint-inventory.xlsx` — actual tables, RPCs, Edge Functions, buckets
- `findings.xlsx` — security & engineering findings with severity and status
- `test-cases.xlsx` — full collected test catalog

## Interactive HTML Dashboards (`Jinja2`)
- `report.html`, `dashboard.html`, `execution-report.html`, `trends.html`
- Branded in ShilpHub Navy (`#0F172A`) & Construction Yellow (`#FACC15`), responsive, searchable, filterable by status and domain.

## Machine-Readable & Markdown Reports
- `execution-results.json`, `junit-results.xml`, `summary.md`, `backend-inventory.md`, `security-review.md`, `executive-summary.md`, `dependency-report.md`, `performance-report.md`, `remediation-guide.md`, `requirements-traceability.md`.

## Metric Formula (Strictly Honest)
- `pass_rate = PASSED / (PASSED + FAILED + ERROR)` (returns `N/A` if denominator is `0`).
- `execution_coverage = (PASSED + FAILED + ERROR + XFAIL + XPASS) / (TOTAL - NOT_APPLICABLE)`.
- All strings are sanitized via `sanitize_text()` to redact JWTs, `sb_secret_` keys, and password assignments.
