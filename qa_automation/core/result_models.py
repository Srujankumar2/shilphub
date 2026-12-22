"""Structured QA test result models and honest metric calculations."""

from __future__ import annotations

from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone
from enum import Enum
from typing import Any

from qa_automation.config.settings import sanitize_text


class TestStatus(str, Enum):
    PASSED = "PASSED"
    FAILED = "FAILED"
    ERROR = "ERROR"
    SKIPPED = "SKIPPED"
    BLOCKED = "BLOCKED"
    NOT_APPLICABLE = "NOT_APPLICABLE"
    XFAIL = "XFAIL"
    XPASS = "XPASS"


@dataclass
class TestResultRecord:
    test_id: str
    requirement_id: str
    domain: str
    module: str
    scenario: str
    environment: str
    expected_result: str
    actual_result: str
    status: str
    severity: str = "MEDIUM"
    duration_ms: float = 0.0
    timestamp: str = field(
        default_factory=lambda: datetime.now(timezone.utc).isoformat()
    )
    evidence_ref: str = ""
    failure_reason: str = ""
    remediation: str = ""
    first_attempt_status: str = ""
    retried: bool = False

    def sanitized(self) -> dict[str, Any]:
        d = asdict(self)
        for field_name in ("actual_result", "failure_reason", "evidence_ref", "remediation"):
            d[field_name] = sanitize_text(str(d.get(field_name, "")))
        return d


@dataclass
class SecurityFinding:
    finding_id: str
    title: str
    severity: str  # CRITICAL | HIGH | MEDIUM | LOW | INFO
    confidence: str  # HIGH | MEDIUM | LOW
    owasp_category: str
    component: str
    evidence: str
    remediation: str
    status: str = "OPEN"  # OPEN | MITIGATED | INFORMATIONAL

    def sanitized(self) -> dict[str, Any]:
        d = asdict(self)
        d["evidence"] = sanitize_text(d["evidence"])
        d["remediation"] = sanitize_text(d["remediation"])
        return d


def compute_metrics(results: list[dict[str, Any]]) -> dict[str, Any]:
    """Compute honest pass rate & execution coverage without ever fabricating numbers.

    Pass rate formula (explicitly documented):
        pass_rate = PASSED / (PASSED + FAILED + ERROR)
    If denominator == 0, pass_rate is None (rendered as 'N/A').
    """
    counts = {s.value: 0 for s in TestStatus}
    for r in results:
        st = str(r.get("status", "")).upper()
        if st in counts:
            counts[st] += 1

    total = len(results)
    denom = counts["PASSED"] + counts["FAILED"] + counts["ERROR"]
    pass_rate = round((counts["PASSED"] / denom) * 100.0, 2) if denom > 0 else None
    executed = denom + counts["XFAIL"] + counts["XPASS"]
    applicable = total - counts["NOT_APPLICABLE"]
    exec_coverage = (
        round((executed / applicable) * 100.0, 2) if applicable > 0 else None
    )

    return {
        "total_records": total,
        "executed_count": executed,
        "applicable_count": applicable,
        "pass_rate_denominator": denom,
        "pass_rate_pct": pass_rate,
        "pass_rate_display": f"{pass_rate:.2f}%" if pass_rate is not None else "N/A",
        "execution_coverage_pct": exec_coverage,
        "execution_coverage_display": (
            f"{exec_coverage:.2f}%" if exec_coverage is not None else "N/A"
        ),
        "counts": counts,
    }
