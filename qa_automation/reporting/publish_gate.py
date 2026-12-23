"""Fail-closed provenance & automatic publishing gate for ShilpHub Continuous QA Reporting.

Enforces:
1. Automatic publication ONLY after a trusted, successful `workflow_run` of
   `ShilpHub Unified E2E QA Pipeline (Optional Orchestrator)` on `main` in
   `Srujankumar2/shilphub`.
2. Manual publication ONLY when `workflow_dispatch` explicitly passes
   `publish_to_public='true'` (default `'false'` = safe dry-run).
3. Artifact provenance validation: refuses to silently replace a newer failed
   run with an older successful run, flags stale/missing artifacts, and
   distinguishes `fresh` vs `historical` vs `blocked` evidence.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

TRUSTED_REPOSITORY = "Srujankumar2/shilphub"
TRUSTED_BRANCH = "main"
TRUSTED_WORKFLOW_NAME = "ShilpHub Unified E2E QA Pipeline (Optional Orchestrator)"
DEFAULT_MAX_ARTIFACT_AGE_DAYS = 14


def evaluate_publish_decision(
    *,
    event_name: str,
    repository: str,
    workflow_name: str = "",
    head_branch: str = "",
    conclusion: str = "",
    head_sha: str = "",
    publish_input: str = "false",
    provenance_ok: bool = True,
) -> dict[str, Any]:
    """Return strict, fail-closed publish decision and human-readable reason."""
    ev = (event_name or "").strip()
    repo = (repository or "").strip()
    wf = (workflow_name or "").strip()
    branch = (head_branch or "").strip()
    conc = (conclusion or "").strip().lower()
    sha = (head_sha or "").strip()
    pub_in = (publish_input or "false").strip().lower()

    if repo != TRUSTED_REPOSITORY:
        return {
            "allow_publish": False,
            "mode": "blocked",
            "reason": f"Untrusted repository '{repo}' (expected '{TRUSTED_REPOSITORY}').",
        }

    if not provenance_ok:
        return {
            "allow_publish": False,
            "mode": "blocked",
            "reason": "Artifact provenance/completeness gate failed; preserving existing public report.",
        }

    if ev == "workflow_dispatch":
        if pub_in == "true":
            return {
                "allow_publish": True,
                "mode": "manual_publish",
                "reason": "Explicit manual workflow_dispatch with publish_to_public=true.",
            }
        return {
            "allow_publish": False,
            "mode": "manual_dry_run",
            "reason": "Manual workflow_dispatch default dry-run (publish_to_public != 'true').",
        }

    if ev == "workflow_run":
        if wf != TRUSTED_WORKFLOW_NAME:
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": f"Untrusted triggering workflow '{wf}' (expected '{TRUSTED_WORKFLOW_NAME}').",
            }
        if branch != TRUSTED_BRANCH:
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": f"Untrusted triggering branch '{branch}' (only '{TRUSTED_BRANCH}' allowed).",
            }
        if conc != "success":
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": f"Triggering workflow conclusion is '{conc}' (must be 'success').",
            }
        if not sha:
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": "Missing triggering commit SHA provenance.",
            }
        return {
            "allow_publish": True,
            "mode": "auto_publish",
            "reason": f"Trusted successful workflow_run on {TRUSTED_BRANCH} at {sha[:7]}.",
        }

    return {
        "allow_publish": False,
        "mode": "blocked",
        "reason": f"Unsupported event '{ev}' for public report publication.",
    }


def validate_artifact_provenance(
    *,
    workflow_file: str,
    latest_run: dict[str, Any] | None,
    latest_success_run: dict[str, Any] | None,
    expected_sha: str = "",
    max_age_days: int = DEFAULT_MAX_ARTIFACT_AGE_DAYS,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Validate artifact selection for a primary QA workflow.

    NEVER silently replaces a newer failed run with an older successful run.
    Returns status in {'fresh', 'historical', 'blocked'}.
    """
    now = now_utc or datetime.now(timezone.utc)

    if not latest_run:
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": None,
            "allow_download": False,
            "reason": f"No runs found for {workflow_file}.",
        }

    latest_conc = str(latest_run.get("conclusion") or "").lower()
    latest_id = latest_run.get("databaseId")
    if latest_conc != "success":
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": latest_id,
            "allow_download": False,
            "reason": (
                f"Newest run {latest_id} for {workflow_file} concluded '{latest_conc}'; "
                "refusing to silently replace it with an older successful run."
            ),
        }

    candidate = latest_success_run or latest_run
    run_id = candidate.get("databaseId")
    head_sha = str(candidate.get("headSha") or "")
    created_raw = str(candidate.get("createdAt") or "")
    if not run_id or not created_raw:
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": run_id,
            "allow_download": False,
            "reason": f"Incomplete provenance metadata for {workflow_file} run {run_id}.",
        }

    created_dt = datetime.fromisoformat(created_raw.replace("Z", "+00:00"))
    age_days = (now - created_dt).total_seconds() / 86400.0
    if age_days > max_age_days:
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": run_id,
            "head_sha": head_sha,
            "age_days": round(age_days, 2),
            "allow_download": False,
            "reason": (
                f"Artifact for {workflow_file} run {run_id} is stale "
                f"({age_days:.1f}d > {max_age_days}d limit)."
            ),
        }

    prov_status = "fresh" if (not expected_sha or head_sha == expected_sha) else "historical"
    return {
        "workflow": workflow_file,
        "status": prov_status,
        "run_id": run_id,
        "head_sha": head_sha,
        "age_days": round(age_days, 2),
        "allow_download": True,
        "reason": f"Verified {prov_status} run {run_id} ({head_sha[:7]}, {age_days:.1f}d old).",
    }


def _cli_decide(args: argparse.Namespace) -> int:
    prov_ok = True
    if args.provenance_file:
        p = Path(args.provenance_file)
        if not p.exists():
            prov_ok = False
        else:
            entries = json.loads(p.read_text(encoding="utf-8"))
            prov_ok = bool(entries) and all(e.get("status") in ("fresh", "historical") for e in entries)

    decision = evaluate_publish_decision(
        event_name=os.getenv("GITHUB_EVENT_NAME", args.event_name),
        repository=os.getenv("GITHUB_REPOSITORY", args.repository),
        workflow_name=os.getenv("TRIGGER_WORKFLOW_NAME", args.workflow_name),
        head_branch=os.getenv("TRIGGER_HEAD_BRANCH", args.head_branch),
        conclusion=os.getenv("TRIGGER_CONCLUSION", args.conclusion),
        head_sha=os.getenv("TRIGGER_HEAD_SHA", args.head_sha),
        publish_input=os.getenv("PUBLISH_TO_PUBLIC", args.publish_input),
        provenance_ok=prov_ok,
    )
    print(json.dumps(decision, indent=2))
    gh_out = os.getenv("GITHUB_OUTPUT", "")
    if gh_out:
        with open(gh_out, "a", encoding="utf-8") as f:
            f.write(f"allow_publish={'true' if decision['allow_publish'] else 'false'}\n")
            f.write(f"publish_mode={decision['mode']}\n")
            f.write(f"publish_reason={decision['reason']}\n")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="ShilpHub QA Publish & Provenance Gate")
    parser.add_argument("--event-name", default="")
    parser.add_argument("--repository", default="")
    parser.add_argument("--workflow-name", default="")
    parser.add_argument("--head-branch", default="")
    parser.add_argument("--conclusion", default="")
    parser.add_argument("--head-sha", default="")
    parser.add_argument("--publish-input", default="false")
    parser.add_argument("--provenance-file", default="")
    return _cli_decide(parser.parse_args(argv))


if __name__ == "__main__":
    raise SystemExit(main())
