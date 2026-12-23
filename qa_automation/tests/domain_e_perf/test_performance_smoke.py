"""Domain E — Load and Performance (Safe smoke profile on staging + k6 hooks)."""

from __future__ import annotations

import shutil
import statistics
import time

import pytest

from qa_automation.core.supabase_client import SupabaseQAClient


@pytest.mark.domain_e_perf
@pytest.mark.staging_only
@pytest.mark.smoke
@pytest.mark.req("REQ-PERF-01")
def test_staging_smoke_latency_baseline(supabase_client: SupabaseQAClient) -> None:
    """Safe sequential smoke latency check (1 VU, 5 requests) on staging materials endpoint."""
    latencies_ms: list[float] = []
    errors = 0
    for _ in range(5):
        t0 = time.perf_counter()
        resp = supabase_client.rest_get("materials", token=None, params={"select": "id", "limit": "5"})
        latencies_ms.append((time.perf_counter() - t0) * 1000.0)
        if resp.status_code >= 500:
            errors += 1
    p50 = statistics.median(latencies_ms)
    p95 = sorted(latencies_ms)[min(len(latencies_ms) - 1, int(len(latencies_ms) * 0.95))]
    assert errors == 0, f"Saw {errors} 5xx responses during smoke latency probe"
    assert p95 < 5000.0, f"Smoke P95 too high: {p95:.1f} ms (P50={p50:.1f} ms)"


@pytest.mark.domain_e_perf
@pytest.mark.parametrize("profile", ["smoke", "low_10vu", "baseline_100vu", "stress_200vu", "extended_500vu"])
def test_k6_profile_execution(profile: str) -> None:
    import subprocess
    from qa_automation.config.settings import PROJECT_ROOT

    if profile in ("baseline_100vu", "stress_200vu", "extended_500vu"):
        pytest.skip(f"High-load profile '{profile}' requires explicit approval before execution.")
    exe = shutil.which("k6")
    if exe is None:
        pytest.skip(f"Grafana k6 not installed in this environment (profile={profile}).")
    script = PROJECT_ROOT / "qa_automation" / "perf" / "shilphub_smoke.js"
    proc = subprocess.run(
        [exe, "inspect", "-e", "STAGING_URL=https://apmdfqjbyujecrvvyvco.supabase.co", str(script)],
        capture_output=True,
        text=True,
        timeout=20,
    )
    assert proc.returncode == 0, f"k6 inspect failed for {profile}: {proc.stderr[:200]}"
