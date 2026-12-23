"""Framework unit tests verifying hard safety guards, sanitization, and metrics."""

from __future__ import annotations

import pytest

from qa_automation.config.settings import (
    LEGACY_PROJECT_REF,
    PROD_PROJECT_REF,
    STAGING_PROJECT_REF,
    QAEnvironment,
    SafetyViolationError,
    load_environment,
    sanitize_text,
)
from qa_automation.core import inventory
from qa_automation.core.result_models import compute_metrics


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_staging_env_blocks_production_mutation_guard() -> None:
    env = QAEnvironment(
        mode="prod_readonly",
        supabase_url=f"https://{PROD_PROJECT_REF}.supabase.co",
        publishable_key="sb_publishable_dummy",
        website_url="https://shilphub.pages.dev",
        accounts={},
        fixtures={},
        allow_mutations=False,
        run_id="unit",
    )
    with pytest.raises(SafetyViolationError):
        env.assert_mutation_allowed("DELETE /rest/v1/materials")


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_staging_env_aborts_on_prod_url_override(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("SHILPHUB_STAGING_URL", f"https://{PROD_PROJECT_REF}.supabase.co")
    monkeypatch.setenv("SHILPHUB_STAGING_PUBLISHABLE_KEY", "sb_publishable_test_only")
    with pytest.raises(SafetyViolationError, match="Production project ref"):
        load_environment(mode="staging")


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_staging_env_aborts_on_legacy_url_override(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("SHILPHUB_STAGING_URL", f"https://{LEGACY_PROJECT_REF}.supabase.co")
    monkeypatch.setenv("SHILPHUB_STAGING_PUBLISHABLE_KEY", "sb_publishable_test_only")
    with pytest.raises(SafetyViolationError, match="Legacy project ref"):
        load_environment(mode="staging")


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_staging_env_aborts_on_secret_key_override(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("SHILPHUB_STAGING_URL", f"https://{STAGING_PROJECT_REF}.supabase.co")
    monkeypatch.setenv("SHILPHUB_STAGING_PUBLISHABLE_KEY", "sb_secret_abcdefghijklmnop")
    with pytest.raises(SafetyViolationError, match="Secret/service_role"):
        load_environment(mode="staging")


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_sanitizer_redacts_secrets_and_jwts() -> None:
    sample = (
        "sb_secret_1234567890abcdef "
        "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.signature123456 "
        "password=SuperSecretValue123"
    )
    cleaned = sanitize_text(sample)
    assert "1234567890abcdef" not in cleaned
    assert "signature123456" not in cleaned
    assert "SuperSecretValue123" not in cleaned
    assert "[REDACTED]" in cleaned
    assert "[JWT_REDACTED]" in cleaned


@pytest.mark.framework
@pytest.mark.smoke
def test_metrics_zero_denominator_returns_na() -> None:
    m = compute_metrics([{"status": "SKIPPED"}, {"status": "NOT_APPLICABLE"}])
    assert m["pass_rate_pct"] is None
    assert m["pass_rate_display"] == "N/A"
    assert m["execution_coverage_pct"] == 0.0


@pytest.mark.framework
@pytest.mark.smoke
def test_metrics_formula_matches_explicit_definition() -> None:
    m = compute_metrics([
        {"status": "PASSED"},
        {"status": "PASSED"},
        {"status": "FAILED"},
        {"status": "ERROR"},
        {"status": "SKIPPED"},
    ])
    assert m["pass_rate_denominator"] == 4
    assert m["pass_rate_pct"] == 50.0
    assert m["executed_count"] == 4


@pytest.mark.framework
@pytest.mark.smoke
def test_inventory_contains_only_approved_modules_and_roles() -> None:
    assert len(inventory.CORE_MODULES) == 8
    assert len(inventory.USER_ROLES) == 5
    assert len(inventory.AI_FEATURES) == 2
    assert len(inventory.PUBLIC_TABLES) == 17  # 16 public + 1 private
    assert len(inventory.STORAGE_BUCKETS) == 2


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_staging_web_url_never_falls_back_to_production(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("SHILPHUB_STAGING_URL", f"https://{STAGING_PROJECT_REF}.supabase.co")
    monkeypatch.setenv("SHILPHUB_STAGING_PUBLISHABLE_KEY", "sb_publishable_test_only")
    monkeypatch.delenv("SHILPHUB_STAGING_WEB_URL", raising=False)
    env = load_environment(mode="staging")
    assert "shilphub.pages.dev" not in env.website_url
    assert env.website_url.startswith("http://127.0.0.1")


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_staging_web_url_aborts_on_production_website(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("SHILPHUB_STAGING_URL", f"https://{STAGING_PROJECT_REF}.supabase.co")
    monkeypatch.setenv("SHILPHUB_STAGING_PUBLISHABLE_KEY", "sb_publishable_test_only")
    monkeypatch.setenv("SHILPHUB_STAGING_WEB_URL", "https://shilphub.pages.dev")
    with pytest.raises(SafetyViolationError, match="Production website URL"):
        load_environment(mode="staging")


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_staging_env_loads_accounts_from_ci_json_secret(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("SHILPHUB_STAGING_URL", f"https://{STAGING_PROJECT_REF}.supabase.co")
    monkeypatch.setenv("SHILPHUB_STAGING_PUBLISHABLE_KEY", "sb_publishable_test_only")
    monkeypatch.setenv(
        "SHILPHUB_STAGING_ACCOUNTS_JSON",
        '{"contractor":{"email":"ci-qa@example.invalid","password":"SyntheticPassword123!"}}',
    )
    env = load_environment(mode="staging")
    assert "contractor" in env.accounts
    assert env.accounts["contractor"].email == "ci-qa@example.invalid"


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_public_sanitizer_scrubs_jwt_and_internal_refs() -> None:
    from qa_automation.reporting.sanitize_for_pages import sanitize_public_text

    raw = (
        f"test[eyJhbGciOiJub25lIn0.eyJzdWIiOiIwMDAwMDAwMC0wMDAwIn0.] "
        f"{PROD_PROJECT_REF} {STAGING_PROJECT_REF} {LEGACY_PROJECT_REF}"
    )
    cleaned = sanitize_public_text(raw)
    assert "eyJhbGciOiJub25lIn0" not in cleaned
    assert PROD_PROJECT_REF not in cleaned
    assert STAGING_PROJECT_REF not in cleaned
    assert LEGACY_PROJECT_REF not in cleaned
    assert "[SYNTHETIC_JWT_REDACTED]" in cleaned


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_public_sanitizer_fails_closed_on_secret() -> None:
    from qa_automation.reporting.sanitize_for_pages import scan_text_for_secrets

    with pytest.raises(RuntimeError, match="fail-closed"):
        scan_text_for_secrets("leak=sb_secret_abcdefghijklmnop", "index.html")


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_staging_env_fails_safely_when_config_missing(
    monkeypatch: pytest.MonkeyPatch, tmp_path
) -> None:
    import qa_automation.config.settings as settings_mod

    monkeypatch.setattr(settings_mod, "PROJECT_ROOT", tmp_path)
    monkeypatch.delenv("SHILPHUB_STAGING_URL", raising=False)
    monkeypatch.delenv("SHILPHUB_STAGING_PUBLISHABLE_KEY", raising=False)
    with pytest.raises(SafetyViolationError, match="Staging configuration missing"):
        load_environment(mode="staging")


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_completeness_gate_rejects_safety_only_report(tmp_path) -> None:
    import json
    from qa_automation.reporting.sanitize_for_pages import validate_completeness

    p = tmp_path / "execution-results.json"
    rows = [{"test_id": f"t{i}", "domain": "Framework", "status": "PASSED"} for i in range(14)]
    p.write_text(json.dumps({"results": rows}), encoding="utf-8")
    with pytest.raises(RuntimeError, match="minimum required"):
        validate_completeness(p, min_inventory=1200)


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_completeness_gate_rejects_missing_primary_domain(tmp_path) -> None:
    import json
    from qa_automation.reporting.sanitize_for_pages import validate_completeness

    p = tmp_path / "execution-results.json"
    rows = [{"test_id": f"t{i}", "domain": "Domain B - Web", "status": "PASSED"} for i in range(1200)]
    p.write_text(json.dumps({"results": rows}), encoding="utf-8")
    with pytest.raises(RuntimeError, match="Missing required workflow domain"):
        validate_completeness(p, min_inventory=1200)


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_completeness_gate_accepts_full_four_domain_report(tmp_path) -> None:
    import json
    from qa_automation.reporting.sanitize_for_pages import validate_completeness

    p = tmp_path / "execution-results.json"
    domains = ["Domain A - Mobile", "Domain B - Web", "Domain D - Security", "Domain E - Performance"]
    rows = [{"test_id": f"t{i}", "domain": domains[i % 4], "status": "PASSED"} for i in range(1200)]
    p.write_text(json.dumps({"results": rows}), encoding="utf-8")
    info = validate_completeness(p, min_inventory=1200)
    assert info["total_records"] == 1200


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_completeness_gate_fails_on_missing_file(tmp_path) -> None:
    from qa_automation.reporting.sanitize_for_pages import validate_completeness

    with pytest.raises(RuntimeError, match="Missing execution results file"):
        validate_completeness(tmp_path / "does-not-exist.json", min_inventory=1200)


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_html_report_escapes_xss_payloads(tmp_path) -> None:
    from qa_automation.reporting.report_generator import generate_all_reports

    xss = "<script>alert('xss')</script>"
    rows = [
        {
            "test_id": f"xss_test_{xss}",
            "requirement_id": "REQ-SEC-01",
            "domain": "Domain D - Security",
            "module": "Reporting",
            "scenario": xss,
            "environment": "staging",
            "expected_result": "escaped",
            "actual_result": xss,
            "status": "PASSED",
            "severity": "HIGH",
            "duration_ms": 1.0,
            "timestamp": "2026-12-23T00:00:00+00:00",
            "evidence_ref": "unit",
            "failure_reason": "",
            "remediation": "",
        }
    ]
    generate_all_reports(rows, tmp_path, run_id="xss_check", env_mode="staging", git_commit="test")
    html = (tmp_path / "index.html").read_text(encoding="utf-8")
    assert "<script>alert('xss')</script>" not in html
    assert "&lt;script&gt;alert(&#39;xss&#39;)&lt;/script&gt;" in html


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_consolidator_deduplicates_renamed_selenium_nodeids() -> None:
    from qa_automation.reporting.consolidate_cloud_and_local import _merge_record, canonicalize_nodeid

    old_id = "qa_automation/tests/domain_b_web/test_selenium_expansion.py::test_selenium_web_ux_and_navigation[home_tagline_visible]"
    new_id = "qa_automation/tests/domain_b_web/test_selenium_expansion.py::test_selenium_web_ux_and_navigation[home_tagline_visible-/]"
    assert canonicalize_nodeid(new_id) == old_id

    merged: dict[str, dict[str, object]] = {}
    aliases: list[dict[str, object]] = []
    _merge_record(merged, {"evidence_ref": old_id, "test_id": "old", "status": "SKIPPED"}, "local", aliases)
    _merge_record(merged, {"evidence_ref": new_id, "test_id": "new", "status": "PASSED"}, "cloud:51325672791", aliases)

    assert len(merged) == 1
    assert merged[old_id]["status"] == "PASSED"
    assert len(aliases) == 1
    assert aliases[0]["original_nodeid"] == new_id
    assert aliases[0]["canonical_nodeid"] == old_id


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_publish_gate_allows_trusted_successful_main_workflow_run() -> None:
    from qa_automation.reporting.publish_gate import TRUSTED_WORKFLOW_NAME, evaluate_publish_decision

    res = evaluate_publish_decision(
        event_name="workflow_run",
        repository="Srujankumar2/shilphub",
        workflow_name=TRUSTED_WORKFLOW_NAME,
        head_branch="main",
        conclusion="success",
        head_sha="3d0945c1234567890",
        provenance_ok=True,
    )
    assert res["allow_publish"] is True
    assert res["mode"] == "auto_publish"


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_publish_gate_blocks_failed_or_untrusted_workflow_run() -> None:
    from qa_automation.reporting.publish_gate import TRUSTED_WORKFLOW_NAME, evaluate_publish_decision

    failed = evaluate_publish_decision(
        event_name="workflow_run",
        repository="Srujankumar2/shilphub",
        workflow_name=TRUSTED_WORKFLOW_NAME,
        head_branch="main",
        conclusion="failure",
        head_sha="3d0945c",
    )
    assert failed["allow_publish"] is False
    untrusted_branch = evaluate_publish_decision(
        event_name="workflow_run",
        repository="Srujankumar2/shilphub",
        workflow_name=TRUSTED_WORKFLOW_NAME,
        head_branch="feature/untrusted",
        conclusion="success",
        head_sha="3d0945c",
    )
    assert untrusted_branch["allow_publish"] is False
    untrusted_repo = evaluate_publish_decision(
        event_name="workflow_run",
        repository="attacker/fork",
        workflow_name=TRUSTED_WORKFLOW_NAME,
        head_branch="main",
        conclusion="success",
        head_sha="3d0945c",
    )
    assert untrusted_repo["allow_publish"] is False


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_publish_gate_manual_dry_run_default_and_explicit_publish() -> None:
    from qa_automation.reporting.publish_gate import evaluate_publish_decision

    dry = evaluate_publish_decision(
        event_name="workflow_dispatch",
        repository="Srujankumar2/shilphub",
        publish_input="false",
        provenance_ok=True,
    )
    assert dry["allow_publish"] is False
    assert dry["mode"] == "manual_dry_run"

    manual = evaluate_publish_decision(
        event_name="workflow_dispatch",
        repository="Srujankumar2/shilphub",
        publish_input="true",
        provenance_ok=True,
    )
    assert manual["allow_publish"] is True
    assert manual["mode"] == "manual_publish"

    blocked_prov = evaluate_publish_decision(
        event_name="workflow_dispatch",
        repository="Srujankumar2/shilphub",
        publish_input="true",
        provenance_ok=False,
    )
    assert blocked_prov["allow_publish"] is False


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_provenance_refuses_older_success_over_newer_failure() -> None:
    from datetime import datetime, timezone
    from qa_automation.reporting.publish_gate import validate_artifact_provenance

    now = datetime(2026, 12, 23, 15, 0, tzinfo=timezone.utc)
    res = validate_artifact_provenance(
        workflow_file="selenium-e2e.yml",
        latest_run={"databaseId": 200, "conclusion": "failure", "headSha": "bbb", "createdAt": "2026-12-23T14:00:00Z"},
        latest_success_run={"databaseId": 100, "conclusion": "success", "headSha": "aaa", "createdAt": "2026-12-23T12:00:00Z"},
        now_utc=now,
    )
    assert res["status"] == "blocked"
    assert res["allow_download"] is False
    assert "older successful run" in res["reason"]


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_provenance_blocks_missing_and_stale_artifacts() -> None:
    from datetime import datetime, timezone
    from qa_automation.reporting.publish_gate import validate_artifact_provenance

    now = datetime(2026, 12, 23, 15, 0, tzinfo=timezone.utc)
    missing = validate_artifact_provenance(
        workflow_file="android-appium-e2e.yml",
        latest_run=None,
        latest_success_run=None,
        now_utc=now,
    )
    assert missing["status"] == "blocked"
    assert missing["allow_download"] is False

    stale = validate_artifact_provenance(
        workflow_file="baseline-load-testing.yml",
        latest_run={"databaseId": 50, "conclusion": "success", "headSha": "oldsha", "createdAt": "2026-11-01T00:00:00Z"},
        latest_success_run={"databaseId": 50, "conclusion": "success", "headSha": "oldsha", "createdAt": "2026-11-01T00:00:00Z"},
        max_age_days=14,
        now_utc=now,
    )
    assert stale["status"] == "blocked"
    assert "stale" in stale["reason"]


@pytest.mark.framework
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_provenance_distinguishes_fresh_vs_historical_evidence() -> None:
    from datetime import datetime, timezone
    from qa_automation.reporting.publish_gate import validate_artifact_provenance

    now = datetime(2026, 12, 23, 15, 0, tzinfo=timezone.utc)
    fresh = validate_artifact_provenance(
        workflow_file="selenium-e2e.yml",
        latest_run={"databaseId": 300, "conclusion": "success", "headSha": "abc123", "createdAt": "2026-12-23T14:00:00Z"},
        latest_success_run={"databaseId": 300, "conclusion": "success", "headSha": "abc123", "createdAt": "2026-12-23T14:00:00Z"},
        expected_sha="abc123",
        now_utc=now,
    )
    assert fresh["status"] == "fresh"
    assert fresh["allow_download"] is True

    hist = validate_artifact_provenance(
        workflow_file="baseline-load-testing.yml",
        latest_run={"databaseId": 299, "conclusion": "success", "headSha": "other99", "createdAt": "2026-12-23T13:00:00Z"},
        latest_success_run={"databaseId": 299, "conclusion": "success", "headSha": "other99", "createdAt": "2026-12-23T13:00:00Z"},
        expected_sha="abc123",
        now_utc=now,
    )
    assert hist["status"] == "historical"
    assert hist["allow_download"] is True
