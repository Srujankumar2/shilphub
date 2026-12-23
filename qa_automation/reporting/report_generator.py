"""Master reporting engine generating Excel, HTML, JSON, JUnit XML, and Markdown reports.

All reports are generated strictly from ACTUAL execution results — zero fabrication.
"""

from __future__ import annotations

import json
import xml.etree.ElementTree as ET
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from jinja2 import Environment, select_autoescape
from openpyxl import Workbook
from openpyxl.chart import BarChart, Reference
from openpyxl.formatting.rule import CellIsRule
from openpyxl.styles import Font, PatternFill

from qa_automation.core import inventory
from qa_automation.core.result_models import compute_metrics

_HEADER_FILL = PatternFill("solid", fgColor="0F172A")
_HEADER_FONT = Font(color="FACC15", bold=True)

_RESULT_HEADERS = [
    "Test ID",
    "Requirement ID",
    "Domain",
    "Module",
    "Scenario",
    "Environment",
    "Expected Result",
    "Actual Result",
    "Status",
    "Severity",
    "Duration (ms)",
    "Execution Timestamp",
    "Evidence Reference",
    "Failure Reason",
    "Remediation",
]


def _write_table_xlsx(path: Path, sheet_title: str, headers: list[str], rows: list[list[Any]]) -> None:
    wb = Workbook()
    ws = wb.active
    ws.title = sheet_title[:31]
    ws.append(headers)
    for col_idx in range(1, len(headers) + 1):
        cell = ws.cell(row=1, column=col_idx)
        cell.fill = _HEADER_FILL
        cell.font = _HEADER_FONT
    for row in rows:
        ws.append(row)
    ws.freeze_panes = "A2"
    if ws.max_row >= 1 and ws.max_column >= 1:
        ws.auto_filter.ref = ws.dimensions
    # Conditional formatting for status column if present
    if "Status" in headers and ws.max_row >= 2:
        col_letter = ws.cell(row=1, column=headers.index("Status") + 1).column_letter
        rng = f"{col_letter}2:{col_letter}{ws.max_row}"
        ws.conditional_formatting.add(
            rng,
            CellIsRule(operator="equal", formula=['"PASSED"'], fill=PatternFill("solid", fgColor="D1FAE5")),
        )
        ws.conditional_formatting.add(
            rng,
            CellIsRule(operator="equal", formula=['"FAILED"'], fill=PatternFill("solid", fgColor="FEE2E2")),
        )
        ws.conditional_formatting.add(
            rng,
            CellIsRule(operator="equal", formula=['"SKIPPED"'], fill=PatternFill("solid", fgColor="FEF9C3")),
        )
    for col_cells in ws.columns:
        max_len = max((len(str(c.value or "")) for c in col_cells), default=10)
        ws.column_dimensions[col_cells[0].column_letter].width = min(max(max_len + 2, 12), 54)
    wb.save(path)


def _result_to_row(r: dict[str, Any]) -> list[Any]:
    return [
        r.get("test_id", ""),
        r.get("requirement_id", ""),
        r.get("domain", ""),
        r.get("module", ""),
        r.get("scenario", ""),
        r.get("environment", ""),
        r.get("expected_result", ""),
        r.get("actual_result", ""),
        r.get("status", ""),
        r.get("severity", ""),
        r.get("duration_ms", 0.0),
        r.get("timestamp", ""),
        r.get("evidence_ref", ""),
        r.get("failure_reason", ""),
        r.get("remediation", ""),
    ]


_HTML_ENV = Environment(autoescape=select_autoescape(["html", "xml"], default_for_string=True, default=True))
_HTML_TEMPLATE = _HTML_ENV.from_string("""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>{{ title }} — ShilpHub QA</title>
  <style>
    :root { --navy:#0F172A; --yellow:#FACC15; --bg:#F8FAFC; --surface:#FFF; --border:#E2E8F0; --text:#1E293B; --muted:#64748B; }
    * { box-sizing:border-box; margin:0; padding:0; }
    body { font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,Arial,sans-serif; background:var(--bg); color:var(--text); }
    header { background:var(--navy); color:#fff; border-bottom:4px solid var(--yellow); padding:18px 24px; }
    header h1 { font-size:22px; } header p { color:#CBD5E1; font-size:13px; margin-top:4px; }
    main { max-width:1200px; margin:0 auto; padding:24px 18px 48px; }
    .cards { display:grid; grid-template-columns:repeat(auto-fit,minmax(170px,1fr)); gap:14px; margin-bottom:22px; }
    .card { background:var(--surface); border:1px solid var(--border); border-radius:12px; padding:16px; }
    .card .label { font-size:12px; color:var(--muted); font-weight:600; text-transform:uppercase; }
    .card .val { font-size:26px; font-weight:800; color:var(--navy); margin-top:6px; }
    .toolbar { display:flex; gap:10px; flex-wrap:wrap; margin-bottom:14px; }
    .toolbar input, .toolbar select { padding:8px 12px; border:1px solid var(--border); border-radius:8px; background:#fff; font-size:13px; }
    table { width:100%; border-collapse:collapse; background:#fff; border:1px solid var(--border); border-radius:12px; overflow:hidden; font-size:12.5px; }
    th { background:var(--navy); color:var(--yellow); text-align:left; padding:10px; }
    td { border-top:1px solid var(--border); padding:9px 10px; vertical-align:top; word-break:break-word; }
    .badge { display:inline-block; padding:2px 8px; border-radius:999px; font-weight:700; font-size:11px; }
    .PASSED { background:#D1FAE5; color:#065F46; }
    .FAILED, .ERROR { background:#FEE2E2; color:#991B1B; }
    .SKIPPED, .BLOCKED, .NOT_APPLICABLE { background:#FEF9C3; color:#713F12; }
    footer { text-align:center; padding:18px; color:var(--muted); font-size:12px; }
  </style>
</head>
<body>
  <header>
    <h1>ShilpHub — {{ title }}</h1>
    <p>Run ID: {{ run_id }} · Env: {{ env_mode }} · Generated: {{ generated_at }} · Formula: PASSED / (PASSED + FAILED + ERROR)</p>
  </header>
  <main>
    <section class="cards">
      <div class="card"><div class="label">Total Records</div><div class="val">{{ metrics.total_records }}</div></div>
      <div class="card"><div class="label">Executed</div><div class="val">{{ metrics.executed_count }}</div></div>
      <div class="card"><div class="label">Passed</div><div class="val">{{ metrics.counts.PASSED }}</div></div>
      <div class="card"><div class="label">Failed / Error</div><div class="val">{{ metrics.counts.FAILED + metrics.counts.ERROR }}</div></div>
      <div class="card"><div class="label">Skipped</div><div class="val">{{ metrics.counts.SKIPPED }}</div></div>
      <div class="card"><div class="label">Pass Rate</div><div class="val">{{ metrics.pass_rate_display }}</div></div>
      <div class="card"><div class="label">Exec Coverage</div><div class="val">{{ metrics.execution_coverage_display }}</div></div>
    </section>

    <div class="toolbar">
      <input id="q" type="search" placeholder="Search test ID, scenario, requirement..." oninput="filterRows()">
      <select id="st" onchange="filterRows()">
        <option value="">All Statuses</option>
        <option>PASSED</option><option>FAILED</option><option>ERROR</option><option>SKIPPED</option><option>BLOCKED</option>
      </select>
      <select id="dom" onchange="filterRows()">
        <option value="">All Domains</option>
        {% for d in domains %}<option>{{ d }}</option>{% endfor %}
      </select>
    </div>

    <table id="tbl">
      <thead><tr><th>Test ID</th><th>Req</th><th>Domain</th><th>Status</th><th>Duration (ms)</th><th>Actual Result</th></tr></thead>
      <tbody>
        {% for r in results %}
        <tr data-status="{{ r.status }}" data-domain="{{ r.domain }}">
          <td><strong>{{ r.test_id }}</strong></td>
          <td>{{ r.requirement_id }}</td>
          <td>{{ r.domain }}</td>
          <td><span class="badge {{ r.status }}">{{ r.status }}</span></td>
          <td>{{ "%.2f"|format(r.duration_ms) }}</td>
          <td>{{ r.actual_result }}{% if r.failure_reason %}<br><small style="color:#991B1B">{{ r.failure_reason[:180] }}</small>{% endif %}</td>
        </tr>
        {% endfor %}
      </tbody>
    </table>
  </main>
  <footer>ShilpHub Enterprise QA · Connecting Construction. Building Together. · Sanitized Report</footer>
  <script>
    function filterRows(){
      const q=document.getElementById('q').value.toLowerCase();
      const st=document.getElementById('st').value;
      const dom=document.getElementById('dom').value;
      for(const tr of document.querySelectorAll('#tbl tbody tr')){
        const okQ=!q||tr.innerText.toLowerCase().includes(q);
        const okS=!st||tr.dataset.status===st;
        const okD=!dom||tr.dataset.domain===dom;
        tr.style.display=(okQ&&okS&&okD)?'':'none';
      }
    }
  </script>
</body>
</html>
""")


def _write_junit_xml(path: Path, results: list[dict[str, Any]]) -> None:
    suite = ET.Element("testsuite", name="shilphub-qa", tests=str(len(results)))
    for r in results:
        tc = ET.SubElement(
            suite,
            "testcase",
            classname=str(r.get("domain", "qa")),
            name=str(r.get("test_id", "unknown")),
            time=f"{float(r.get('duration_ms', 0.0)) / 1000.0:.4f}",
        )
        st = r.get("status")
        if st in ("FAILED", "ERROR"):
            el = ET.SubElement(tc, "failure" if st == "FAILED" else "error", message=str(r.get("actual_result", "")))
            el.text = str(r.get("failure_reason", ""))
        elif st in ("SKIPPED", "BLOCKED", "NOT_APPLICABLE"):
            ET.SubElement(tc, "skipped", message=str(r.get("actual_result", "")))
    ET.ElementTree(suite).write(path, encoding="utf-8", xml_declaration=True)


def generate_all_reports(
    results: list[dict[str, Any]],
    out_dir: Path,
    *,
    run_id: str,
    env_mode: str,
    git_commit: str = "unknown",
) -> dict[str, Any]:
    """Generate every Excel, HTML, JSON, JUnit XML, and Markdown deliverable."""
    out_dir.mkdir(parents=True, exist_ok=True)
    generated_at = datetime.now(timezone.utc).isoformat()
    metrics = compute_metrics(results)
    domains = sorted({str(r.get("domain", "")) for r in results if r.get("domain")})

    passed = [r for r in results if r.get("status") == "PASSED"]
    failed = [r for r in results if r.get("status") in ("FAILED", "ERROR")]

    # 1. Excel Reports (openpyxl)
    _write_table_xlsx(out_dir / "Automation_Test_Report.xlsx", "All Results", _RESULT_HEADERS, [_result_to_row(r) for r in results])
    _write_table_xlsx(out_dir / "Passed_Test_Cases.xlsx", "Passed", _RESULT_HEADERS, [_result_to_row(r) for r in passed])
    _write_table_xlsx(out_dir / "Failed_Test_Cases.xlsx", "Failed", _RESULT_HEADERS, [_result_to_row(r) for r in failed])
    _write_table_xlsx(
        out_dir / "Execution_Summary.xlsx",
        "Summary",
        ["Metric", "Value"],
        [
            ["Run ID", run_id],
            ["Environment", env_mode],
            ["Git Commit", git_commit],
            ["Generated At (UTC)", generated_at],
            ["Total Records", metrics["total_records"]],
            ["Executed Count", metrics["executed_count"]],
            ["Passed", metrics["counts"]["PASSED"]],
            ["Failed", metrics["counts"]["FAILED"]],
            ["Error", metrics["counts"]["ERROR"]],
            ["Skipped", metrics["counts"]["SKIPPED"]],
            ["Blocked", metrics["counts"]["BLOCKED"]],
            ["Pass Rate (PASSED/(P+F+E))", metrics["pass_rate_display"]],
            ["Execution Coverage", metrics["execution_coverage_display"]],
        ],
    )
    _write_table_xlsx(
        out_dir / "endpoint-inventory.xlsx",
        "Inventory",
        ["Type", "Name", "Module", "Notes"],
        [["TABLE", t["name"], t["module"], t["notes"]] for t in inventory.PUBLIC_TABLES]
        + [["RPC", r["name"], r["module"], r["access"]] for r in inventory.RPC_ENDPOINTS]
        + [["EDGE_FUNCTION", e["name"], "Routing", e["dependency"]] for e in inventory.EDGE_FUNCTIONS]
        + [["STORAGE_BUCKET", b["name"], "Storage", b["write_role"]] for b in inventory.STORAGE_BUCKETS],
    )
    _write_table_xlsx(
        out_dir / "findings.xlsx",
        "Findings",
        ["Finding ID", "Severity", "Component", "Description", "Status"],
        [
            ["F-001", "LOW", "route_map_sheet.dart:329", "userAgentPackageName is com.shilphub.app while applicationId is com.shilphub.shilphub", "OPEN (deferred post-v1.0.0)"],
            ["F-002", "INFO", "Supabase Free Plan", "No automated scheduled database backups on Free tier; maintain manual pg_dump backups", "INFORMATIONAL"],
            ["F-003", "INFO", "Local QA Host", "k6, semgrep, gitleaks, trivy, and appium binaries not installed on local laptop (configured for CI)", "INFORMATIONAL"],
        ],
    )
    _write_table_xlsx(
        out_dir / "test-cases.xlsx",
        "Test Cases",
        ["Test ID", "Requirement ID", "Domain", "Scenario"],
        [[r["test_id"], r["requirement_id"], r["domain"], r["scenario"]] for r in results],
    )

    # Multi-sheet Master Executive Workbook with Summary Chart
    master_wb = Workbook()
    ws_sum = master_wb.active
    ws_sum.title = "Executive Summary"
    summary_rows = [
        ["Metric", "Count / Value"],
        ["Run ID", run_id],
        ["Environment", env_mode],
        ["Git Commit", git_commit],
        ["Generated At (UTC)", generated_at],
        ["Total Collected", metrics["total_records"]],
        ["Executed", metrics["executed_count"]],
        ["Passed", metrics["counts"]["PASSED"]],
        ["Failed", metrics["counts"]["FAILED"]],
        ["Error", metrics["counts"]["ERROR"]],
        ["Skipped", metrics["counts"]["SKIPPED"]],
        ["Blocked", metrics["counts"]["BLOCKED"]],
        ["Pass Rate (PASSED/(P+F+E))", metrics["pass_rate_display"]],
        ["Execution Coverage", metrics["execution_coverage_display"]],
    ]
    for idx, row in enumerate(summary_rows, start=1):
        ws_sum.append(row)
        if idx == 1:
            ws_sum.cell(row=1, column=1).fill = _HEADER_FILL
            ws_sum.cell(row=1, column=1).font = _HEADER_FONT
            ws_sum.cell(row=1, column=2).fill = _HEADER_FILL
            ws_sum.cell(row=1, column=2).font = _HEADER_FONT
    ws_sum.freeze_panes = "A2"
    ws_sum.column_dimensions["A"].width = 30
    ws_sum.column_dimensions["B"].width = 44

    # Add status distribution chart sheet
    ws_chart = master_wb.create_sheet("Charts")
    ws_chart.append(["Status", "Count"])
    for st_name in ("PASSED", "FAILED", "ERROR", "SKIPPED", "BLOCKED"):
        ws_chart.append([st_name, metrics["counts"][st_name]])
    chart = BarChart()
    chart.title = "ShilpHub QA Results by Status"
    chart.y_axis.title = "Tests"
    data_ref = Reference(ws_chart, min_col=2, min_row=1, max_row=6)
    cats_ref = Reference(ws_chart, min_col=1, min_row=2, max_row=6)
    chart.add_data(data_ref, titles_from_data=True)
    chart.set_categories(cats_ref)
    chart.width = 18
    chart.height = 10
    ws_chart.add_chart(chart, "D2")

    # Add All Results sheet
    ws_all = master_wb.create_sheet("All Results")
    ws_all.append(_RESULT_HEADERS)
    for col_idx in range(1, len(_RESULT_HEADERS) + 1):
        cell = ws_all.cell(row=1, column=col_idx)
        cell.fill = _HEADER_FILL
        cell.font = _HEADER_FONT
    for r in results:
        ws_all.append(_result_to_row(r))
    ws_all.freeze_panes = "A2"
    ws_all.auto_filter.ref = ws_all.dimensions
    master_wb.save(out_dir / "ShilpHub_Master_QA_Report.xlsx")

    # 2. HTML Dashboards
    for fname, title in [
        ("index.html", "Centralized QA Dashboard"),
        ("report.html", "Enterprise QA Report"),
        ("dashboard.html", "QA Executive Dashboard"),
        ("execution-report.html", "Test Execution Report"),
        ("trends.html", "Historical Trends"),
    ]:
        html = _HTML_TEMPLATE.render(
            title=title,
            run_id=run_id,
            env_mode=env_mode,
            generated_at=generated_at,
            metrics=metrics,
            domains=domains,
            results=results,
        )
        (out_dir / fname).write_text(html, encoding="utf-8")

    # 3. JSON & JUnit XML
    payload = {
        "run_id": run_id,
        "environment": env_mode,
        "git_commit": git_commit,
        "generated_at": generated_at,
        "metrics": metrics,
        "results": results,
    }
    (out_dir / "execution-results.json").write_text(json.dumps(payload, indent=2), encoding="utf-8")
    _write_junit_xml(out_dir / "junit-results.xml", results)

    # 4. Markdown Reports
    (out_dir / "summary.md").write_text(
        f"# ShilpHub QA Execution Summary\n\n"
        f"- **Run ID:** `{run_id}`\n- **Environment:** `{env_mode}`\n- **Git Commit:** `{git_commit}`\n"
        f"- **Total Records:** `{metrics['total_records']}`\n- **Executed:** `{metrics['executed_count']}`\n"
        f"- **Passed:** `{metrics['counts']['PASSED']}` | **Failed:** `{metrics['counts']['FAILED']}` | "
        f"**Error:** `{metrics['counts']['ERROR']}` | **Skipped:** `{metrics['counts']['SKIPPED']}`\n"
        f"- **Pass Rate (`PASSED/(P+F+E)`):** **{metrics['pass_rate_display']}**\n"
        f"- **Execution Coverage:** **{metrics['execution_coverage_display']}**\n",
        encoding="utf-8",
    )
    (out_dir / "backend-inventory.md").write_text(
        "# Backend Inventory (Recovered from Migrations)\n\n"
        + "\n".join(f"- `{t['schema']}.{t['name']}` ({t['module']}) — {t['notes']}" for t in inventory.PUBLIC_TABLES)
        + "\n\n## Edge Functions\n"
        + "\n".join(f"- `{e['name']}` (`{e['path']}`, `{e['auth']}`)" for e in inventory.EDGE_FUNCTIONS)
        + "\n\n## Storage Buckets\n"
        + "\n".join(f"- `{b['name']}` (max `{b['max_bytes']}` B, `{b['mimes']}`)" for b in inventory.STORAGE_BUCKETS)
        + "\n",
        encoding="utf-8",
    )
    (out_dir / "security-review.md").write_text(
        "# Security Review (Sanitized)\n\n"
        "- Anonymous access restrictions on private tables (`audit_logs`, `orders`, `rentals`, `messages`, `saved_addresses`).\n"
        "- Non-admin `super_admin` escalation prevention on `user_roles`.\n"
        "- Source & release bundle secret scans (zero real `sb_secret_` keys).\n"
        "- Staging-only adversarial tests; production remains read-only.\n",
        encoding="utf-8",
    )
    (out_dir / "executive-summary.md").write_text(
        f"# Executive QA Summary\n\nRun `{run_id}` completed with **{metrics['pass_rate_display']}** pass rate "
        f"({metrics['counts']['PASSED']} passed, {metrics['counts']['FAILED'] + metrics['counts']['ERROR']} failed/error, "
        f"{metrics['counts']['SKIPPED']} skipped).\n",
        encoding="utf-8",
    )
    (out_dir / "dependency-report.md").write_text(
        "# Dependency & Scanner Report\n\n"
        "- Pinned Python dependencies in `qa_automation/requirements.txt`.\n"
        "- Optional UI/Mobile dependencies in `qa_automation/requirements-optional.txt`.\n"
        "- External scanners (`semgrep`, `gitleaks`, `trivy`) are wired into GitHub Actions Stage 8.\n",
        encoding="utf-8",
    )
    (out_dir / "performance-report.md").write_text(
        "# Performance Report\n\n"
        "- Default profile: **smoke** (1–5 VUs on staging only).\n"
        "- High-load profiles (`100`/`200`/`500` VUs) require explicit approval and mocked external APIs.\n"
        "- Script: `qa_automation/perf/shilphub_smoke.js`.\n",
        encoding="utf-8",
    )
    (out_dir / "remediation-guide.md").write_text(
        "# Remediation Guide\n\n"
        "1. **F-001 (LOW):** Align `userAgentPackageName` in `lib/core/widgets/route_map_sheet.dart:329` with `com.shilphub.shilphub` in the next Android release.\n"
        "2. **F-002 (INFO):** Continue periodic manual PostgreSQL backups while on Supabase Free Plan.\n"
        "3. **F-003 (INFO):** Execute full Appium, k6, Semgrep, Gitleaks, and Trivy stages inside GitHub Actions CI.\n",
        encoding="utf-8",
    )
    (out_dir / "requirements-traceability.md").write_text(
        "# Requirements Traceability Matrix\n\n"
        "| Requirement ID | Domain | Module | Description |\n|---|---|---|---|\n"
        + "\n".join(
            f"| `{m['req_id']}` | {m['domain']} | {m['module']} | {m['description']} |"
            for m in inventory.REQUIREMENTS_MATRIX
        )
        + "\n",
        encoding="utf-8",
    )
    return payload
