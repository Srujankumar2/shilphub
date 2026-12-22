"""Root pytest configuration: environment safety, fixtures, and real-result capture."""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path
from typing import Any

import pytest

# Ensure project root is importable when pytest runs from any directory
PROJECT_ROOT = Path(__file__).resolve().parents[1]
if str(PROJECT_ROOT) not in sys.path:
    sys.path.insert(0, str(PROJECT_ROOT))

from qa_automation.config.settings import QAEnvironment, load_environment, sanitize_text
from qa_automation.core.result_models import TestResultRecord, TestStatus
from qa_automation.core.supabase_client import SupabaseQAClient

_COLLECTED_RESULTS: list[dict[str, Any]] = []


def pytest_addoption(parser: pytest.Parser) -> None:
    parser.addoption(
        "--qa-env",
        action="store",
        default=os.getenv("SHILPHUB_QA_ENV", "staging"),
        help="Target environment: 'staging' (default) or 'prod_readonly'.",
    )
    parser.addoption(
        "--results-file",
        action="store",
        default=os.getenv("SHILPHUB_QA_RESULTS_FILE", ""),
        help="Optional path to write structured JSON results after pytest completes.",
    )


def pytest_configure(config: pytest.Config) -> None:
    for mark in (
        "domain_a_mobile: Domain A - Mobile Frontend (Appium)",
        "domain_b_web: Domain B - Web Frontend (Playwright/HTTP)",
        "domain_c_backend: Domain C - Backend Functional API (Supabase)",
        "domain_d_security: Domain D - Security Assessment (SAST/DAST/RLS)",
        "domain_e_perf: Domain E - Load and Performance (k6/Latency)",
        "framework: QA Framework & Safety Guard unit tests",
        "smoke: Fast smoke checks",
        "staging_only: Requires staging environment (aborts on prod)",
        "prod_readonly: Safe read-only checks against production",
        "req(id): Traceability requirement ID",
    ):
        config.addinivalue_line("markers", mark)


@pytest.fixture(scope="session")
def qa_env(pytestconfig: pytest.Config) -> QAEnvironment:
    return load_environment(mode=str(pytestconfig.getoption("--qa-env")))


@pytest.fixture(scope="session")
def staging_env(pytestconfig: pytest.Config) -> QAEnvironment:
    mode = str(pytestconfig.getoption("--qa-env")).lower()
    if mode != "staging":
        pytest.skip("Staging-only test skipped in non-staging mode.")
    return load_environment(mode="staging")


@pytest.fixture(scope="session")
def supabase_client(staging_env: QAEnvironment) -> SupabaseQAClient:
    client = SupabaseQAClient(staging_env)
    yield client
    client.close()


def _infer_domain(nodeid: str) -> tuple[str, str]:
    n = nodeid.replace("\\", "/")
    if "domain_a_mobile" in n:
        return "Domain A - Mobile", "Android/Appium"
    if "domain_b_web" in n:
        return "Domain B - Web", "Web/Distribution"
    if "domain_c_backend" in n:
        return "Domain C - Backend", "Supabase API"
    if "domain_d_security" in n:
        return "Domain D - Security", "Security/RLS/SAST"
    if "domain_e_perf" in n:
        return "Domain E - Performance", "Latency/k6"
    return "Framework", "Safety & Core"


@pytest.hookimpl(hookwrapper=True)
def pytest_runtest_makereport(item: pytest.Item, call: pytest.CallInfo[Any]):
    outcome = yield
    report = outcome.get_result()

    # Record call phase OR setup skip/error OR teardown error
    if report.when == "call" or (report.when == "setup" and report.outcome in ("skipped", "failed")):
        domain, default_module = _infer_domain(item.nodeid)
        req_mark = item.get_closest_marker("req")
        req_id = str(req_mark.args[0]) if (req_mark and req_mark.args) else "REQ-GEN"

        if report.passed:
            status = TestStatus.XPASS.value if hasattr(report, "wasxfail") else TestStatus.PASSED.value
            actual = "Assertion succeeded"
            failure_reason = ""
        elif report.skipped:
            if hasattr(report, "wasxfail"):
                status = TestStatus.XFAIL.value
                actual = f"Expected failure: {report.wasxfail}"
            else:
                status = TestStatus.SKIPPED.value
                reason = report.longrepr[2] if isinstance(report.longrepr, tuple) and len(report.longrepr) >= 3 else str(report.longrepr)
                actual = sanitize_text(str(reason))
            failure_reason = ""
        else:
            status = TestStatus.ERROR.value if report.when == "setup" else TestStatus.FAILED.value
            actual = "Assertion or runtime failure"
            failure_reason = sanitize_text(str(report.longrepr))[:600]

        rec = TestResultRecord(
            test_id=item.nodeid.split("::")[-1][:90],
            requirement_id=req_id,
            domain=domain,
            module=default_module,
            scenario=item.nodeid.replace("::", " > "),
            environment=str(item.config.getoption("--qa-env")),
            expected_result="Test assertion passes without error",
            actual_result=actual,
            status=status,
            severity="HIGH" if "Security" in domain else "MEDIUM",
            duration_ms=round(float(report.duration) * 1000.0, 2),
            evidence_ref=item.nodeid,
            failure_reason=failure_reason,
            first_attempt_status=status,
            retried=False,
        )
        _COLLECTED_RESULTS.append(rec.sanitized())


def pytest_sessionfinish(session: pytest.Session, exitstatus: int) -> None:
    out_file = str(session.config.getoption("--results-file") or "")
    if not out_file:
        return
    path = Path(out_file)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(_COLLECTED_RESULTS, indent=2), encoding="utf-8")
