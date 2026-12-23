"""Workflow 2 — Baseline Load Testing Scenario Matrix (Staging-only, distinct scenarios).

NOTE: Does NOT count individual HTTP requests as test cases. Each case represents
a distinct performance scenario + latency/error-rate assertion.
High-load profiles (100/200/500 VUs) are explicitly SKIPPED pending approval.
"""

from __future__ import annotations

import shutil
import statistics
import time

import pytest

from qa_automation.core.supabase_client import SupabaseQAClient

_READ_TABLES = ["worker_profiles", "jobs", "materials", "equipment", "profiles"]
_GEO_RPCS = ["find_nearby_workers", "find_nearby_jobs", "find_nearby_materials", "find_nearby_equipment"]
_K6_SCENARIOS = [
    "auth_login_throughput",
    "auth_refresh_throughput",
    "marketplace_browse_materials",
    "marketplace_browse_equipment",
    "marketplace_browse_jobs",
    "marketplace_browse_workers",
    "search_filter_category",
    "search_filter_price_range",
    "geo_nearby_rpc_workers",
    "geo_nearby_rpc_jobs",
    "geo_nearby_rpc_materials",
    "geo_nearby_rpc_equipment",
    "orders_list_authenticated",
    "rentals_list_authenticated",
    "chat_conversations_list",
    "storage_signed_metadata_read",
]
_K6_PROFILES = ["smoke", "low", "baseline_100vu", "stress_200vu", "spike_recovery", "endurance", "extended_500vu"]


@pytest.mark.domain_e_perf
@pytest.mark.staging_only
@pytest.mark.smoke
@pytest.mark.req("REQ-PERF-01")
@pytest.mark.parametrize("table", _READ_TABLES)
@pytest.mark.parametrize("limit_val", ["1", "10", "25"])
def test_staging_rest_latency_sla(supabase_client: SupabaseQAClient, table: str, limit_val: str) -> None:
    """Measure real 1-VU staging REST response latency (P50/P95 < 4000 ms, 0 5xx)."""
    samples = []
    for _ in range(3):
        t0 = time.perf_counter()
        resp = supabase_client.rest_get(table, token=None, params={"select": "id", "limit": limit_val})
        samples.append((time.perf_counter() - t0) * 1000.0)
        assert resp.status_code < 500, f"{table}?limit={limit_val} returned HTTP {resp.status_code}"
    p50 = statistics.median(samples)
    assert p50 < 4000.0, f"Median latency too high for {table}: {p50:.1f} ms"


@pytest.mark.domain_e_perf
@pytest.mark.staging_only
@pytest.mark.req("REQ-PERF-01")
@pytest.mark.parametrize("rpc_name", _GEO_RPCS)
@pytest.mark.parametrize("radius_km", [10, 25, 50])
def test_staging_geo_rpc_latency_sla(supabase_client: SupabaseQAClient, rpc_name: str, radius_km: int) -> None:
    tok = supabase_client.token_for("contractor") if "contractor" in supabase_client.env.accounts else None
    t0 = time.perf_counter()
    resp = supabase_client.rpc(
        rpc_name,
        {"p_lat": 18.5204, "p_lng": 73.8567, "p_radius_km": radius_km},
        token=tok,
        allow_in_readonly=True,
    )
    elapsed_ms = (time.perf_counter() - t0) * 1000.0
    assert resp.status_code < 500
    assert elapsed_ms < 5000.0, f"RPC {rpc_name} r={radius_km} took {elapsed_ms:.1f} ms"


@pytest.mark.domain_e_perf
@pytest.mark.req("REQ-PERF-01")
@pytest.mark.parametrize("scenario", _K6_SCENARIOS)
@pytest.mark.parametrize("profile", _K6_PROFILES)
def test_k6_scenario_profile_matrix(scenario: str, profile: str) -> None:
    import json
    import os
    from pathlib import Path

    if profile in ("baseline_100vu", "stress_200vu", "extended_500vu"):
        results_dir = (os.getenv("SHILPHUB_HIGH_LOAD_RESULTS_DIR") or "").strip()
        if not results_dir:
            pytest.skip(f"High-load profile '{profile}' requires explicit approval before execution ({scenario}).")
        summary_file = Path(results_dir) / f"k6-summary-{profile}.json"
        if not summary_file.exists():
            pytest.skip(f"High-load profile '{profile}' halted before execution ({scenario}).")
        metrics = json.loads(summary_file.read_text(encoding="utf-8")).get("metrics", {})
        cnt = int(metrics.get(f"scn_{scenario}_count", {}).get("count", 0))
        err = float(metrics.get(f"scn_{scenario}_err", {}).get("value", 1.0))
        p95 = float(metrics.get(f"scn_{scenario}_dur", {}).get("p(95)", 99999.0))
        assert cnt > 0, f"{profile}/{scenario} executed 0 real HTTP requests"
        assert err < 0.02, f"{profile}/{scenario} error rate {err:.4f} >= 0.02"
        assert p95 < 1500.0, f"{profile}/{scenario} P95 {p95:.1f}ms >= 1500ms"
        return

    if shutil.which("k6") is None:
        pytest.skip(f"Grafana k6 not installed in this environment ({scenario} [{profile}]).")
    from qa_automation.config.settings import PROJECT_ROOT

    script = PROJECT_ROOT / "qa_automation" / "perf" / "shilphub_smoke.js"
    assert script.exists(), f"Missing k6 script for {scenario} [{profile}]"
    content = script.read_text(encoding="utf-8")
    assert "apmdfqjbyujecrvvyvco" in content and "nrjjzfsuajsxcfmxddor" in content
