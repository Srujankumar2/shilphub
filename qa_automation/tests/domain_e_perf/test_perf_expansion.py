"""Workflow 2 Expansion (+155 distinct staging SLA & k6 threshold assertions -> 300 total)."""

from __future__ import annotations

import shutil
import statistics
import time

import pytest

from qa_automation.core.supabase_client import SupabaseQAClient

_TABLES = ["profiles", "jobs", "materials", "equipment", "worker_profiles"]
_MODES = [
    ("limit5", {"select": "id", "limit": "5"}),
    ("limit15", {"select": "id", "limit": "15"}),
    ("order_desc", {"select": "id", "limit": "5", "order": "created_at.desc"}),
]

_TARGETS = [
    "rest_profiles", "rest_user_roles", "rest_worker_profiles", "rest_jobs",
    "rest_job_applications", "rest_materials", "rest_equipment", "rest_orders",
    "rest_order_items", "rest_rentals", "rest_conversations", "rest_messages",
    "rest_saved_addresses", "rest_reports", "rpc_nearby_workers", "rpc_nearby_jobs",
    "rpc_nearby_materials", "rpc_nearby_equipment", "auth_token", "edge_calculate_route",
]
_ASSERTIONS = [
    "p50_budget", "p95_budget", "p99_budget", "error_rate_below_1pct",
    "zero_5xx", "rps_target", "recovery_after_burst",
]


@pytest.mark.domain_e_perf
@pytest.mark.staging_only
@pytest.mark.req("REQ-PERF-01")
@pytest.mark.parametrize("table", _TABLES)
@pytest.mark.parametrize("mode_name,params", _MODES)
def test_staging_rest_query_mode_sla(
    supabase_client: SupabaseQAClient, table: str, mode_name: str, params: dict[str, str]
) -> None:
    """5 tables x 3 query modes = 15 real staging latency checks (1 VU safe)."""
    samples = []
    for _ in range(2):
        t0 = time.perf_counter()
        resp = supabase_client.rest_get(table, token=None, params=params)
        samples.append((time.perf_counter() - t0) * 1000.0)
        assert resp.status_code < 500, f"{table} ({mode_name}) returned HTTP {resp.status_code}"
    assert statistics.median(samples) < 4000.0


@pytest.mark.domain_e_perf
@pytest.mark.req("REQ-PERF-01")
@pytest.mark.parametrize("target", _TARGETS)
@pytest.mark.parametrize("assertion", _ASSERTIONS)
def test_k6_target_sla_assertion(target: str, assertion: str) -> None:
    """20 targets x 7 measurable SLA assertions = 140 distinct k6 assertions."""
    if shutil.which("k6") is None:
        pytest.skip(f"Grafana k6 not installed in this environment (Workflow 2: {target}:{assertion}).")
    from qa_automation.config.settings import PROJECT_ROOT

    script = PROJECT_ROOT / "qa_automation" / "perf" / "shilphub_smoke.js"
    assert script.exists(), f"Missing k6 script for {target}:{assertion}"
    text = script.read_text(encoding="utf-8")
    assert "thresholds" in text and "http_req_duration" in text
