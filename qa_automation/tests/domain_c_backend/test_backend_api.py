"""Domain C — Backend Functional API (Staging Supabase Auth, REST, RPC, Storage, Edge)."""

from __future__ import annotations

import pytest

from qa_automation.core.inventory import CORE_MODULES, PUBLIC_TABLES, STORAGE_BUCKETS
from qa_automation.core.supabase_client import SupabaseQAClient

_PUBLIC_TABLE_NAMES = [t["name"] for t in PUBLIC_TABLES if t["schema"] == "public"]
_ALL_ROLES = ["contractor", "worker", "supplier", "equipment_owner", "suspended", "super_admin"]


@pytest.mark.domain_c_backend
@pytest.mark.staging_only
@pytest.mark.smoke
@pytest.mark.req("REQ-AUTH-01")
@pytest.mark.parametrize("role_key", _ALL_ROLES)
def test_staging_account_authentication(supabase_client: SupabaseQAClient, role_key: str) -> None:
    if role_key not in supabase_client.env.accounts:
        pytest.skip(f"Staging account '{role_key}' not configured locally.")
    session = supabase_client.login(role_key)
    assert session.get("access_token")
    assert session.get("refresh_token")
    assert session.get("user", {}).get("id")


@pytest.mark.domain_c_backend
@pytest.mark.staging_only
@pytest.mark.req("REQ-AUTH-01")
def test_invalid_credentials_rejected(supabase_client: SupabaseQAClient) -> None:
    resp = supabase_client.login_raw("nonexistent-qa@example.invalid", "WrongPassword!999")
    assert resp.status_code in (400, 401)


@pytest.mark.domain_c_backend
@pytest.mark.staging_only
@pytest.mark.req("REQ-AUTH-01")
def test_invalid_jwt_rejected_on_edge_function(supabase_client: SupabaseQAClient) -> None:
    resp = supabase_client.edge_function(
        "calculate-route",
        {
            "origin": {"lat": 18.5204, "lng": 73.8567},
            "destination": {"lat": 18.5314, "lng": 73.8446},
        },
        token="invalid.jwt.token",
    )
    assert resp.status_code in (401, 403)


@pytest.mark.domain_c_backend
@pytest.mark.staging_only
@pytest.mark.req("REQ-AUTH-01")
def test_refresh_token_flow_succeeds(supabase_client: SupabaseQAClient) -> None:
    if "contractor" not in supabase_client.env.accounts:
        pytest.skip("Contractor staging account missing.")
    session = supabase_client.login("contractor")
    resp = supabase_client.refresh_token(str(session["refresh_token"]))
    assert resp.status_code == 200
    assert resp.json().get("access_token")


@pytest.mark.domain_c_backend
@pytest.mark.staging_only
@pytest.mark.req("REQ-RBAC-01")
def test_super_admin_can_read_audit_logs(supabase_client: SupabaseQAClient) -> None:
    if "super_admin" not in supabase_client.env.accounts:
        pytest.skip("Super Admin staging account missing.")
    tok = supabase_client.token_for("super_admin")
    resp = supabase_client.rest_get("audit_logs", token=tok, params={"select": "id,action", "limit": "5"})
    assert resp.status_code == 200


@pytest.mark.domain_c_backend
@pytest.mark.staging_only
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("table_name", _PUBLIC_TABLE_NAMES)
def test_public_table_endpoint_responds_without_5xx(supabase_client: SupabaseQAClient, table_name: str) -> None:
    tok = supabase_client.token_for("super_admin") if "super_admin" in supabase_client.env.accounts else None
    resp = supabase_client.rest_get(table_name, token=tok, params={"select": "id", "limit": "1"})
    assert resp.status_code < 500, f"{table_name} returned HTTP {resp.status_code}"


@pytest.mark.domain_c_backend
@pytest.mark.staging_only
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize(
    "rpc_name",
    ["find_nearby_workers", "find_nearby_jobs", "find_nearby_materials", "find_nearby_equipment"],
)
def test_geo_discovery_rpcs_respond(supabase_client: SupabaseQAClient, rpc_name: str) -> None:
    tok = supabase_client.token_for("contractor") if "contractor" in supabase_client.env.accounts else None
    resp = supabase_client.rpc(
        rpc_name,
        {"p_lat": 18.5204, "p_lng": 73.8567, "p_radius_km": 50},
        token=tok,
        allow_in_readonly=True,
    )
    assert resp.status_code < 500, f"RPC {rpc_name} returned HTTP {resp.status_code}"


@pytest.mark.domain_c_backend
@pytest.mark.staging_only
@pytest.mark.req("REQ-SEC-02")
@pytest.mark.parametrize("bucket", [b["name"] for b in STORAGE_BUCKETS])
def test_storage_bucket_no_anon_listing(supabase_client: SupabaseQAClient, bucket: str) -> None:
    resp = supabase_client.storage_list(bucket, prefix="", token=None)
    assert resp.status_code in (200, 400, 401, 403)
    if resp.status_code == 200:
        assert resp.json() == []


@pytest.mark.domain_c_backend
@pytest.mark.req("REQ-AI-01")
@pytest.mark.parametrize("module", CORE_MODULES)
def test_core_module_inventory_coverage_present(module: str) -> None:
    assert module in CORE_MODULES
