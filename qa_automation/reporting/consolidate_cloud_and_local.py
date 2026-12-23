"""Consolidate downloaded GitHub Actions cloud run artifacts with latest local QA results.

Deduplicates strictly by stable pytest nodeid (`evidence_ref`), prefers PASSED over
SKIPPED when a test actually executed in one environment, and preserves source tags
('local' vs 'cloud:<run_id>') without double-counting.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path
from typing import Any

PROJECT_ROOT = Path(__file__).resolve().parents[2]
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

from qa_automation.core.result_models import compute_metrics
from qa_automation.reporting.report_generator import generate_all_reports

CLOUD_ROOT = PROJECT_ROOT / "qa_automation" / "reports" / "cloud_runs"
LOCAL_JSON = PROJECT_ROOT / "qa_automation" / "reports" / "latest" / "execution-results.json"
OUT_DIR = PROJECT_ROOT / "qa_automation" / "reports" / "consolidated"

_RANK = {"PASSED": 4, "FAILED": 5, "ERROR": 5, "XPASS": 4, "XFAIL": 3, "BLOCKED": 2, "SKIPPED": 1, "NOT_APPLICABLE": 0}

_SELENIUM_EXPANSION_RE = re.compile(
    r"^(.*test_selenium_expansion\.py::test_selenium_web_ux_and_navigation\[[^\]\-/][^\]/]*?)-/.*\]$"
)


def canonicalize_nodeid(nodeid: str) -> str:
    """Normalize known renamed pytest nodeids to their stable canonical identity.

    Specifically maps the 19 `test_selenium_web_ux_and_navigation[case_name-/route]`
    IDs emitted by run 51325672791 back to `test_selenium_web_ux_and_navigation[case_name]`.
    """
    raw = str(nodeid or "").replace("\\", "/")
    m = _SELENIUM_EXPANSION_RE.match(raw)
    if m:
        return f"{m.group(1)}]"
    return raw


def _find_files(pattern: str) -> list[Path]:
    return sorted(CLOUD_ROOT.rglob(pattern))


def _extract_run_num(path: Path) -> int:
    for p in path.parts:
        tail = p.split("_")[-1]
        if tail.isdigit() and len(tail) >= 6:
            return int(tail)
    return 0


def _merge_record(
    merged: dict[str, dict[str, Any]],
    record: dict[str, Any],
    source_tag: str,
    historical: list[dict[str, Any]],
    run_order: int = 0,
) -> None:
    raw_ref = str(record.get("evidence_ref") or record.get("test_id"))
    key = canonicalize_nodeid(raw_ref)
    item = dict(record)
    item["evidence_ref"] = key
    if key != raw_ref:
        item["test_id"] = key.split("::")[-1][:90]
        historical.append(
            {
                "source": source_tag,
                "original_nodeid": raw_ref,
                "canonical_nodeid": key,
                "status": item.get("status"),
            }
        )
    item["environment"] = f"{record.get('environment', 'staging')} [{source_tag}]"
    item["_run_order"] = run_order
    existing = merged.get(key)
    if existing is None:
        merged[key] = item
        return
    new_exec = item.get("status") in ("PASSED", "FAILED", "ERROR", "XPASS", "XFAIL")
    old_exec = existing.get("status") in ("PASSED", "FAILED", "ERROR", "XPASS", "XFAIL")
    # Latest executed result wins over older executed result; any executed beats SKIPPED.
    if new_exec and not old_exec:
        merged[key] = item
    elif new_exec and old_exec and run_order >= int(existing.get("_run_order", 0)):
        merged[key] = item
    elif not new_exec and not old_exec and _RANK.get(str(item.get("status", "")), 0) > _RANK.get(str(existing.get("status", "")), 0):
        merged[key] = item


def main() -> int:
    merged: dict[str, dict[str, Any]] = {}
    per_run_summary: list[dict[str, Any]] = []
    historical_aliases: list[dict[str, Any]] = []

    # 1. Load local latest results (order 0)
    if LOCAL_JSON.exists():
        loc = json.loads(LOCAL_JSON.read_text(encoding="utf-8"))
        per_run_summary.append({
            "source": "local_latest",
            "run_id": loc.get("run_id"),
            "git_commit": loc.get("git_commit"),
            "metrics": loc.get("metrics"),
        })
        for r in loc.get("results", []):
            _merge_record(merged, r, "local", historical_aliases, run_order=0)

    # 2. Load each cloud/local verification execution-results.json in chronological run_id order
    json_files = sorted(_find_files("execution-results.json"), key=_extract_run_num)
    for idx, jf in enumerate(json_files, start=1):
        data = json.loads(jf.read_text(encoding="utf-8"))
        run_num = _extract_run_num(jf)
        run_tag = next((p for p in jf.parts if p.startswith(("android_", "selenium_", "load_", "security_", "local_"))), "cloud")
        order = run_num if run_num > 0 else idx
        per_run_summary.append({
            "source": run_tag,
            "run_id": data.get("run_id"),
            "git_commit": data.get("git_commit"),
            "metrics": data.get("metrics"),
        })
        for r in data.get("results", []):
            _merge_record(merged, r, f"cloud:{run_tag}", historical_aliases, run_order=order)

    # 3. Inspect k6-summary.json & gitleaks-report.json if downloaded
    k6_files = _find_files("k6-summary.json")
    k6_metrics: dict[str, Any] = {}
    if k6_files:
        k6 = json.loads(k6_files[0].read_text(encoding="utf-8"))
        m = k6.get("metrics", {})
        dur = m.get("http_req_duration", {})
        fail = m.get("http_req_failed", {})
        iters = m.get("iterations", {})
        k6_metrics = {
            "http_req_duration_avg_ms": round(float(dur.get("avg", 0)), 2),
            "http_req_duration_med_ms": round(float(dur.get("med", 0)), 2),
            "http_req_duration_p90_ms": round(float(dur.get("p(90)", 0)), 2),
            "http_req_duration_p95_ms": round(float(dur.get("p(95)", 0)), 2),
            "http_req_duration_max_ms": round(float(dur.get("max", 0)), 2),
            "http_req_failed_rate": float(fail.get("value", 0)),
            "iterations": int(iters.get("count", 0)),
        }

    gitleaks_files = _find_files("gitleaks-report.json")
    gitleaks_count: int | None = None
    if gitleaks_files:
        raw_gl = gitleaks_files[0].read_text(encoding="utf-8").strip()
        if raw_gl:
            gl = json.loads(raw_gl)
            gitleaks_count = len(gl) if isinstance(gl, list) else 0
        else:
            gitleaks_count = 0

    consolidated_results = sorted(
        ({k: v for k, v in rec.items() if k != "_run_order"} for rec in merged.values()),
        key=lambda x: (str(x.get("domain")), str(x.get("test_id"))),
    )
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    history_path = OUT_DIR / "run_history.json"
    history_path.write_text(
        json.dumps(
            {
                "per_run_summary": per_run_summary,
                "canonical_aliases_mapped": len(historical_aliases),
                "historical_aliases": historical_aliases,
            },
            indent=2,
        ),
        encoding="utf-8",
    )
    payload = generate_all_reports(
        consolidated_results,
        OUT_DIR,
        run_id="consolidated_local_plus_cloud_runs",
        env_mode="staging+cloud_verified",
        git_commit="HEAD",
    )

    print("=== PER-RUN SUMMARY ===")
    for s in per_run_summary:
        m = s["metrics"]
        print(f"  {s['source']} | total={m['total_records']} exec={m['executed_count']} pass={m['counts']['PASSED']} fail={m['counts']['FAILED']} skip={m['counts']['SKIPPED']} rate={m['pass_rate_display']}")
    print("=== CONSOLIDATED (DEDUPLICATED) ===")
    cm = payload["metrics"]
    print(f"  UNIQUE_TOTAL={cm['total_records']} EXEC={cm['executed_count']} PASS={cm['counts']['PASSED']} FAIL={cm['counts']['FAILED']} ERROR={cm['counts']['ERROR']} SKIP={cm['counts']['SKIPPED']} RATE={cm['pass_rate_display']} COV={cm['execution_coverage_display']}")
    if k6_metrics:
        print("=== K6 CLOUD METRICS ===")
        print(" ", json.dumps(k6_metrics))
    print(f"=== GITLEAKS FINDINGS COUNT: {gitleaks_count} ===")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
