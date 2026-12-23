"""Master ShilpHub QA test runner supporting domain, smoke, security, perf, and report-only modes."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[1]
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

from qa_automation.reporting.report_generator import generate_all_reports


def _git_commit() -> str:
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=PROJECT_ROOT, text=True
        ).strip()
    except Exception:
        return "unknown"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="ShilpHub Enterprise QA Master Runner")
    parser.add_argument("--env", default="staging", choices=["staging", "prod_readonly"])
    parser.add_argument(
        "--suite",
        default="all",
        choices=["all", "smoke", "framework", "mobile", "web", "backend", "security", "perf"],
    )
    parser.add_argument("--collect-only", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--fail-fast", action="store_true")
    parser.add_argument("--parallel", action="store_true", help="Enable pytest-xdist (-n auto)")
    parser.add_argument("--report-only", action="store_true", help="Regenerate reports from latest JSON")
    parser.add_argument("--output-dir", default="", help="Override report output directory")
    parser.add_argument(
        "--min-coverage",
        type=float,
        default=0.0,
        help="Fail with exit code 2 if execution coverage percentage is below this threshold.",
    )
    parser.add_argument(
        "--mode",
        default="full",
        choices=["smoke", "full"],
        help="Explicit execution mode: 'smoke' or 'full'.",
    )
    args = parser.parse_args(argv)

    run_id = datetime.now(timezone.utc).strftime("%Y%m%d_%H%M%S")
    out_dir = Path(args.output_dir) if args.output_dir else PROJECT_ROOT / "qa_automation" / "reports" / "latest"
    results_json = out_dir / "pytest-raw-results.json"

    if args.report_only:
        raw = json.loads(results_json.read_text(encoding="utf-8"))
        generate_all_reports(raw, out_dir, run_id=run_id, env_mode=args.env, git_commit=_git_commit())
        print(f"Reports regenerated in {out_dir}")
        return 0

    marker_map = {
        "all": "",
        "smoke": "smoke",
        "framework": "framework",
        "mobile": "domain_a_mobile",
        "web": "domain_b_web",
        "backend": "domain_c_backend",
        "security": "domain_d_security",
        "perf": "domain_e_perf",
    }

    cmd = [
        sys.executable,
        "-m",
        "pytest",
        str(PROJECT_ROOT / "qa_automation" / "tests"),
        f"--qa-env={args.env}",
        f"--results-file={results_json}",
        "-v",
    ]
    marker = marker_map[args.suite]
    if marker:
        cmd.extend(["-m", marker])
    if args.collect_only:
        cmd.append("--collect-only")
    if args.fail_fast:
        cmd.append("-x")
    if args.parallel:
        cmd.extend(["-n", "auto"])

    if args.dry_run:
        print("DRY RUN:", " ".join(cmd))
        return 0

    out_dir.mkdir(parents=True, exist_ok=True)
    proc = subprocess.run(cmd, cwd=PROJECT_ROOT)

    if not args.collect_only and results_json.exists():
        raw = json.loads(results_json.read_text(encoding="utf-8"))
        summary = generate_all_reports(
            raw,
            out_dir,
            run_id=run_id,
            env_mode=args.env,
            git_commit=_git_commit(),
        )
        m = summary["metrics"]
        print(
            f"\nREPORT GENERATED: {out_dir} | mode={args.mode} total={m['total_records']} "
            f"executed={m['executed_count']} passed={m['counts']['PASSED']} "
            f"failed={m['counts']['FAILED']} error={m['counts']['ERROR']} "
            f"skipped={m['counts']['SKIPPED']} pass_rate={m['pass_rate_display']} "
            f"coverage={m['execution_coverage_display']}"
        )
        cov = m.get("execution_coverage_pct")
        if args.min_coverage > 0.0 and (cov is None or cov < args.min_coverage):
            print(
                f"ERROR (coverage gate): Actual coverage {m['execution_coverage_display']} "
                f"is below required minimum {args.min_coverage:.2f}%."
            )
            return 2

    return proc.returncode


if __name__ == "__main__":
    raise SystemExit(main())
