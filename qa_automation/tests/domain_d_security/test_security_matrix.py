"""Workflow 4 — Vulnerability & Security Scan Matrix (Staging-only OWASP / RLS / RBAC / IDOR).

Zero destructive exploitation; strictly safe negative probes against staging.
Does NOT count scanner findings as test cases.
"""

from __future__ import annotations

import pytest

from qa_automation.core.supabase_client import SupabaseQAClient

_NON_ADMIN_ROLES = ["contractor", "worker", "supplier", "equipment_owner", "suspended"]
_ALL_TABLES_PRIVATE = ["audit_logs", "orders", "order_items", "rentals", "conversations", "conversation_members", "messages", "saved_addresses", "reports"]
_ADMIN_RPCS = ["admin_assign_role", "admin_revoke_role", "admin_set_account_status", "admin_set_verification", "log_admin_event"]
_INJECTION_PAYLOADS = [
    "' OR '1'='1",
    "1; DROP TABLE orders;--",
    "' UNION SELECT null,null--",
    "<script>alert(1)</script>",
    "{{7*7}}",
    "../../etc/passwd",
]
_INVALID_JWTS = [
    "not-a-jwt",
    "eyJhbGciOiJub25lIn0.eyJzdWIiOiIwMDAwMDAwMC0wMDAwLTAwMDAtMDAwMC0wMDAwMDAwMDAwMDAifQ.",
    "eyJhbGciOiJIUzI1NiJ9.eyJleHAiOjEwfQ.badsig",
    "",
]
_BUCKETS = ["material-images", "equipment-images"]
_BAD_MIMES = ["text/html", "application/javascript", "application/x-executable", "image/svg+xml"]


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize("table", _ALL_TABLES_PRIVATE)
def test_anon_denied_every_private_table(supabase_client: SupabaseQAClient, table: str) -> None:
    resp = supabase_client.rest_get(table, token=None, params={"select": "id", "limit": "5"})
    assert resp.status_code in (401, 403) or (resp.status_code == 200 and resp.json() == [])


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-RBAC-01")
@pytest.mark.parametrize("role_key", _NON_ADMIN_ROLES)
@pytest.mark.parametrize("rpc_name", _ADMIN_RPCS)
def test_non_admin_blocked_from_admin_rpcs(supabase_client: SupabaseQAClient, role_key: str, rpc_name: str) -> None:
    if role_key not in supabase_client.env.accounts:
        pytest.skip(f"Staging account '{role_key}' missing.")
    tok = supabase_client.token_for(role_key)
    uid = supabase_client.user_id_for(role_key)
    payload_map = {
        "admin_assign_role": {"p_user_id": uid, "p_role": "super_admin"},
        "admin_revoke_role": {"p_user_id": uid, "p_role": "contractor"},
        "admin_set_account_status": {"p_user_id": uid, "p_status": "active", "p_reason": "qa-probe"},
        "admin_set_verification": {"p_user_id": uid, "p_verified": True, "p_reason": "qa-probe"},
        "log_admin_event": {"p_action": "qa_probe", "p_target_type": "user", "p_target_id": uid},
    }
    resp = supabase_client.rpc(rpc_name, payload_map[rpc_name], token=tok)
    assert resp.status_code in (400, 401, 403, 404), f"{role_key} invoked {rpc_name} -> HTTP {resp.status_code}"


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize("table", ["materials", "equipment", "jobs", "worker_profiles"])
@pytest.mark.parametrize("payload", _INJECTION_PAYLOADS)
def test_public_catalog_injection_resistance(supabase_client: SupabaseQAClient, table: str, payload: str) -> None:
    col = "trade" if table == "worker_profiles" else "title"
    resp = supabase_client.rest_get(table, token=None, params={col: f"eq.{payload}", "select": "id", "limit": "1"})
    assert resp.status_code < 500
    if resp.status_code == 200:
        assert resp.json() == []


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-AUTH-01")
@pytest.mark.parametrize("bad_jwt", _INVALID_JWTS)
def test_edge_function_rejects_malformed_jwt(supabase_client: SupabaseQAClient, bad_jwt: str) -> None:
    resp = supabase_client.edge_function(
        "calculate-route",
        {"origin": {"lat": 18.52, "lng": 73.85}, "destination": {"lat": 18.53, "lng": 73.84}},
        token=bad_jwt if bad_jwt else None,
    )
    assert resp.status_code in (401, 403)


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-SEC-02")
@pytest.mark.parametrize("bucket", _BUCKETS)
@pytest.mark.parametrize("bad_mime", _BAD_MIMES)
def test_storage_rejects_disallowed_mime_or_anon(supabase_client: SupabaseQAClient, bucket: str, bad_mime: str) -> None:
    resp = supabase_client.storage_upload(
        bucket,
        "qa_unauth/probe.bin",
        b"qa-probe",
        bad_mime,
        token=None,
    )
    assert resp.status_code in (400, 401, 403, 415)


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-SEC-02")
@pytest.mark.parametrize("bucket", _BUCKETS)
@pytest.mark.parametrize("role_key", ["contractor", "worker", "suspended"])
def test_storage_rejects_unauthorized_roles(supabase_client: SupabaseQAClient, bucket: str, role_key: str) -> None:
    if role_key not in supabase_client.env.accounts:
        pytest.skip(f"Staging account '{role_key}' missing.")
    tok = supabase_client.token_for(role_key)
    uid = supabase_client.user_id_for(role_key)
    resp = supabase_client.storage_upload(
        bucket,
        f"{uid}/qa_forbidden.png",
        b"\x89PNG\r\n\x1a\n",
        "image/png",
        token=tok,
    )
    assert resp.status_code in (400, 401, 403)
