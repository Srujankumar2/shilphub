"""Fail-closed provenance & automatic publishing gate for ShilpHub Continuous QA Reporting.

Enforces:
1. Automatic publication ONLY after a trusted, successful `workflow_run` of
   `ShilpHub Unified E2E QA Pipeline (Optional Orchestrator)` on `main` in
   `Srujankumar2/shilphub`, validating the triggering workflow's own repository.
2. Explicit manual publication (`publish_to_public='true'`) ONLY on `main`
   in `Srujankumar2/shilphub` (feature-branch dry-runs remain permitted).
3. Exactly four distinct expected primary workflow provenance records,
   failing closed on missing, duplicate, unexpected, malformed, stale, future,
   incompatible-ancestry, or newer-failed/incomplete runs.
4. Safe single-line sanitization for all values written to `GITHUB_OUTPUT`.
5. Final publication requires provenance, completeness, report generation,
   and sanitization gates to all succeed.
"""

from __future__ import annotations

import argparse
import json
import os
import re
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any

TRUSTED_REPOSITORY = "Srujankumar2/shilphub"
TRUSTED_BRANCH = "main"
TRUSTED_WORKFLOW_NAME = "ShilpHub Unified E2E QA Pipeline (Optional Orchestrator)"
DEFAULT_MAX_ARTIFACT_AGE_DAYS = 14
MAX_CLOCK_SKEW_MINUTES = 5

REQUIRED_WORKFLOWS: tuple[str, ...] = (
    "android-appium-e2e.yml",
    "baseline-load-testing.yml",
    "selenium-e2e.yml",
    "vulnerability-security-scan.yml",
)

_SHA_RE = re.compile(r"^[0-9a-fA-F]{7,40}$")


def sanitize_github_output_value(value: str, max_len: int = 240) -> str:
    """Strip CR/LF and control characters before writing to GITHUB_OUTPUT."""
    cleaned = re.sub(r"[\r\n\x00-\x1f\x7f]+", " ", str(value or "")).strip()
    return cleaned[:max_len]


def evaluate_publish_decision(
    *,
    event_name: str,
    repository: str,
    source_repository: str = "",
    workflow_name: str = "",
    head_branch: str = "",
    conclusion: str = "",
    head_sha: str = "",
    publish_input: str = "false",
    provenance_ok: bool = False,
    completeness_ok: bool = True,
    reports_ok: bool = True,
    sanitization_ok: bool = True,
) -> dict[str, Any]:
    """Return strict, fail-closed publish decision and human-readable reason.

    `provenance_ok` defaults to False (fail closed).
    """
    ev = (event_name or "").strip()
    repo = (repository or "").strip()
    src_repo = (source_repository or repo).strip()
    wf = (workflow_name or "").strip()
    branch = (head_branch or "").strip()
    conc = (conclusion or "").strip().lower()
    sha = (head_sha or "").strip()
    pub_in = (publish_input or "false").strip().lower()

    if repo != TRUSTED_REPOSITORY:
        return {
            "allow_publish": False,
            "mode": "blocked",
            "reason": f"Untrusted target repository '{repo}' (expected '{TRUSTED_REPOSITORY}').",
        }

    if src_repo != TRUSTED_REPOSITORY:
        return {
            "allow_publish": False,
            "mode": "blocked",
            "reason": f"Untrusted triggering source repository '{src_repo}' (expected '{TRUSTED_REPOSITORY}').",
        }

    if ev == "workflow_dispatch":
        if pub_in != "true":
            return {
                "allow_publish": False,
                "mode": "manual_dry_run",
                "reason": "Manual workflow_dispatch default dry-run (publish_to_public != 'true').",
            }
        if branch != TRUSTED_BRANCH:
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": f"Manual public publishing restricted to '{TRUSTED_BRANCH}' (got '{branch or 'empty'}').",
            }
        if not provenance_ok:
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": "Artifact provenance gate failed; preserving existing public report.",
            }
        if not (completeness_ok and reports_ok and sanitization_ok):
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": "Completeness, report generation, or sanitization gate failed; preserving existing public report.",
            }
        return {
            "allow_publish": True,
            "mode": "manual_publish",
            "reason": f"Explicit manual publish on {TRUSTED_BRANCH} with all gates verified.",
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
        if not _SHA_RE.match(sha):
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": "Missing or malformed triggering commit SHA provenance.",
            }
        if not provenance_ok:
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": "Artifact provenance gate failed; preserving existing public report.",
            }
        if not (completeness_ok and reports_ok and sanitization_ok):
            return {
                "allow_publish": False,
                "mode": "blocked",
                "reason": "Completeness, report generation, or sanitization gate failed; preserving existing public report.",
            }
        return {
            "allow_publish": True,
            "mode": "auto_publish",
            "reason": f"Trusted successful workflow_run on {TRUSTED_BRANCH} at {sha[:7]} with all gates verified.",
        }

    return {
        "allow_publish": False,
        "mode": "blocked",
        "reason": f"Unsupported event '{ev}' for public report publication.",
    }


def _parse_utc_timestamp(raw: str) -> datetime | None:
    if not raw or not isinstance(raw, str):
        return None
    try:
        dt = datetime.fromisoformat(raw.replace("Z", "+00:00"))
        if dt.tzinfo is None:
            return None
        return dt.astimezone(timezone.utc)
    except ValueError:
        return None


def validate_artifact_provenance(
    *,
    workflow_file: str,
    latest_run: dict[str, Any] | None,
    latest_success_run: dict[str, Any] | None,
    expected_sha: str = "",
    is_ancestor: bool | None = None,
    max_age_days: int = DEFAULT_MAX_ARTIFACT_AGE_DAYS,
    now_utc: datetime | None = None,
) -> dict[str, Any]:
    """Validate artifact selection for a primary QA workflow (fail-closed)."""
    now = now_utc or datetime.now(timezone.utc)

    if workflow_file not in REQUIRED_WORKFLOWS:
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": None,
            "allow_download": False,
            "reason": f"Unexpected workflow '{workflow_file}'.",
        }

    if not latest_run or not isinstance(latest_run, dict):
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": None,
            "allow_download": False,
            "reason": f"No runs found for {workflow_file}.",
        }

    latest_status = str(latest_run.get("status") or "completed").lower()
    latest_conc = str(latest_run.get("conclusion") or "").lower()
    latest_id = latest_run.get("databaseId")
    if latest_status != "completed" or latest_conc != "success":
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": latest_id,
            "allow_download": False,
            "reason": (
                f"Newest run {latest_id} for {workflow_file} is status='{latest_status}', "
                f"conclusion='{latest_conc}'; refusing to replace with an older successful run."
            ),
        }

    candidate = latest_success_run or latest_run
    run_id = candidate.get("databaseId")
    head_sha = str(candidate.get("headSha") or "").strip()
    head_branch = str(candidate.get("headBranch") or "").strip()
    head_repo = str(candidate.get("repository") or TRUSTED_REPOSITORY).strip()
    created_raw = str(candidate.get("createdAt") or "").strip()
    event = str(candidate.get("event") or "").strip()

    if not run_id or not _SHA_RE.match(head_sha) or not created_raw:
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": run_id,
            "allow_download": False,
            "reason": f"Incomplete provenance metadata for {workflow_file} run {run_id}.",
        }

    if head_repo != TRUSTED_REPOSITORY:
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": run_id,
            "allow_download": False,
            "reason": f"Untrusted artifact repository '{head_repo}' for {workflow_file}.",
        }

    created_dt = _parse_utc_timestamp(created_raw)
    if created_dt is None:
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": run_id,
            "allow_download": False,
            "reason": f"Invalid timestamp '{created_raw}' for {workflow_file} run {run_id}.",
        }

    if created_dt > now + timedelta(minutes=MAX_CLOCK_SKEW_MINUTES):
        return {
            "workflow": workflow_file,
            "status": "blocked",
            "run_id": run_id,
            "allow_download": False,
            "reason": f"Future timestamp '{created_raw}' rejected for {workflow_file} run {run_id}.",
        }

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

    if expected_sha and head_sha != expected_sha:
        if is_ancestor is False:
            return {
                "workflow": workflow_file,
                "status": "blocked",
                "run_id": run_id,
                "head_sha": head_sha,
                "head_branch": head_branch,
                "event": event,
                "allow_download": False,
                "reason": (
                    f"Artifact commit {head_sha[:7]} for {workflow_file} is NOT an ancestor of "
                    f"target commit {expected_sha[:7]}; rejected as incompatible."
                ),
            }
        if is_ancestor is None:
            return {
                "workflow": workflow_file,
                "status": "blocked",
                "run_id": run_id,
                "head_sha": head_sha,
                "allow_download": False,
                "reason": (
                    f"Unverified commit ancestry for {workflow_file} ({head_sha[:7]} vs {expected_sha[:7]}); "
                    "fail-closed."
                ),
            }
        prov_status = "historical"
    else:
        prov_status = "fresh"

    return {
        "workflow": workflow_file,
        "status": prov_status,
        "run_id": run_id,
        "repository": head_repo,
        "head_branch": head_branch,
        "head_sha": head_sha,
        "event": event,
        "created_at": created_raw,
        "age_days": round(age_days, 2),
        "allow_download": True,
        "reason": f"Verified {prov_status} run {run_id} ({head_sha[:7]}, {age_days:.1f}d old).",
    }


def validate_provenance_manifest(records: Any) -> tuple[bool, str]:
    """Require exactly the 4 distinct expected primary workflow provenance records."""
    if not isinstance(records, list):
        return False, "Provenance manifest must be a JSON array."
    if len(records) != len(REQUIRED_WORKFLOWS):
        return False, f"Expected exactly {len(REQUIRED_WORKFLOWS)} provenance records, got {len(records)}."

    seen: set[str] = set()
    for rec in records:
        if not isinstance(rec, dict):
            return False, "Malformed provenance record (expected object)."
        wf = str(rec.get("workflow") or "").strip()
        if wf not in REQUIRED_WORKFLOWS:
            return False, f"Unexpected workflow '{wf}' in provenance manifest."
        if wf in seen:
            return False, f"Duplicate provenance record for '{wf}'."
        seen.add(wf)
        if rec.get("status") not in ("fresh", "historical"):
            return False, f"Workflow '{wf}' provenance status is '{rec.get('status')}' (blocked)."
        if not _SHA_RE.match(str(rec.get("head_sha") or "")):
            return False, f"Workflow '{wf}' missing valid commit SHA."
        if not rec.get("run_id"):
            return False, f"Workflow '{wf}' missing run_id."

    missing = set(REQUIRED_WORKFLOWS) - seen
    if missing:
        return False, f"Missing required workflow provenance records: {sorted(missing)}."
    return True, "All 4 primary workflow provenance records verified."


def _cli_decide(args: argparse.Namespace) -> int:
    prov_ok = False
    prov_reason = "No provenance file provided (fail-closed)."
    if args.provenance_file:
        p = Path(args.provenance_file)
        if not p.exists():
            prov_ok = False
            prov_reason = f"Missing provenance file: {p.name}"
        else:
            try:
                entries = json.loads(p.read_text(encoding="utf-8"))
                prov_ok, prov_reason = validate_provenance_manifest(entries)
            except Exception as exc:
                prov_ok = False
                prov_reason = f"Invalid provenance manifest JSON: {exc}"

    decision = evaluate_publish_decision(
        event_name=os.getenv("GITHUB_EVENT_NAME", args.event_name),
        repository=os.getenv("GITHUB_REPOSITORY", args.repository),
        source_repository=os.getenv("TRIGGER_SOURCE_REPOSITORY", args.source_repository),
        workflow_name=os.getenv("TRIGGER_WORKFLOW_NAME", args.workflow_name),
        head_branch=os.getenv("TRIGGER_HEAD_BRANCH", args.head_branch),
        conclusion=os.getenv("TRIGGER_CONCLUSION", args.conclusion),
        head_sha=os.getenv("TRIGGER_HEAD_SHA", args.head_sha),
        publish_input=os.getenv("PUBLISH_TO_PUBLIC", args.publish_input),
        provenance_ok=prov_ok,
        completeness_ok=(os.getenv("COMPLETENESS_OK", "true").lower() == "true"),
        reports_ok=(os.getenv("REPORTS_OK", "true").lower() == "true"),
        sanitization_ok=(os.getenv("SANITIZATION_OK", "true").lower() == "true"),
    )
    decision["provenance_summary"] = prov_reason
    print(json.dumps(decision, indent=2))
    gh_out = os.getenv("GITHUB_OUTPUT", "")
    if gh_out:
        with open(gh_out, "a", encoding="utf-8") as f:
            f.write(f"allow_publish={'true' if decision['allow_publish'] else 'false'}\n")
            f.write(f"publish_mode={sanitize_github_output_value(decision['mode'])}\n")
            f.write(f"publish_reason={sanitize_github_output_value(decision['reason'])}\n")
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="ShilpHub QA Publish & Provenance Gate")
    parser.add_argument("--event-name", default="")
    parser.add_argument("--repository", default="")
    parser.add_argument("--source-repository", default="")
    parser.add_argument("--workflow-name", default="")
    parser.add_argument("--head-branch", default="")
    parser.add_argument("--conclusion", default="")
    parser.add_argument("--head-sha", default="")
    parser.add_argument("--publish-input", default="false")
    parser.add_argument("--provenance-file", default="")
    return _cli_decide(parser.parse_args(argv))


if __name__ == "__main__":
    raise SystemExit(main())
