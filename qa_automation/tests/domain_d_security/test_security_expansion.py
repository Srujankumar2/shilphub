"""Workflow 4 Expansion (+161 real staging security & negative-input checks -> 300 total)."""

from __future__ import annotations

import httpx
import pytest

from qa_automation.config.settings import PROD_WEBSITE_URL
from qa_automation.core.inventory import PUBLIC_TABLES
from qa_automation.core.supabase_client import SupabaseQAClient

_PUBLIC_TABLE_NAMES = [t["name"] for t in PUBLIC_TABLES if t["schema"] == "public"]  # 16
_NON_ADMIN_ROLES = ["contractor", "worker", "supplier", "equipment_owner", "suspended"]  # 5
_FILTER_FUZZ = ["eq.null", "gt.0;DROP", "ilike.*<script>*", "in.(00000000-0000-0000-0000-000000000000)"]  # 4
_LIVE_SEC_ROUTES = ["/", "/download", "/login", "/register", "/admin", "/admin/access-denied"]  # 6
_MISSING_APIKEY_TABLES = ["profiles", "orders", "rentals", "messages", "audit_logs", "saved_addresses"]  # 6
_AUTH_NEG_CASES = [
    ("empty_password", {"email": "qa@example.invalid", "password": ""}),
    ("oversized_email", {"email": ("a" * 260) + "@example.invalid", "password": "Password123!"}),
    ("sqli_email", {"email": "' OR 1=1--@example.invalid", "password": "Password123!"}),
    ("missing_email", {"password": "Password123!"}),
    ("empty_payload", {}),
]  # 5


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize("table", _PUBLIC_TABLE_NAMES)
@pytest.mark.parametrize("fuzz_filter", _FILTER_FUZZ)
def test_postgrest_malformed_filter_safe(
    supabase_client: SupabaseQAClient, table: str, fuzz_filter: str
) -> None:
    """16 tables x 4 malformed filter payloads = 64 real staging checks."""
    resp = supabase_client.rest_get(table, token=None, params={"id": fuzz_filter, "select": "id", "limit": "1"})
    assert resp.status_code < 500, f"{table} ({fuzz_filter}) returned HTTP {resp.status_code}"


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-RBAC-01")
@pytest.mark.parametrize("table", _PUBLIC_TABLE_NAMES)
@pytest.mark.parametrize("role_key", _NON_ADMIN_ROLES)
def test_non_admin_rls_read_never_5xx_or_leaks_audit(
    supabase_client: SupabaseQAClient, table: str, role_key: str
) -> None:
    """16 tables x 5 non-admin roles = 80 real staging RLS boundary checks."""
    if role_key not in supabase_client.env.accounts:
        pytest.skip(f"Staging account '{role_key}' missing.")
    tok = supabase_client.token_for(role_key)
    resp = supabase_client.rest_get(table, token=tok, params={"select": "id", "limit": "1"})
    assert resp.status_code < 500, f"{table} as {role_key} returned HTTP {resp.status_code}"
    if table == "audit_logs":
        assert resp.status_code in (401, 403) or (resp.status_code == 200 and resp.json() == [])


@pytest.mark.domain_d_security
@pytest.mark.prod_readonly
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize("route", _LIVE_SEC_ROUTES)
def test_live_website_https_no_server_5xx(route: str) -> None:
    """6 read-only HTTPS checks on live production website."""
    with httpx.Client(timeout=15.0, follow_redirects=True) as client:
        resp = client.get(f"{PROD_WEBSITE_URL}{route}")
    assert resp.status_code == 200
    assert str(resp.url).startswith("https://")


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize("table", _MISSING_APIKEY_TABLES)
def test_staging_rest_rejects_missing_apikey(supabase_client: SupabaseQAClient, table: str) -> None:
    """6 staging REST endpoints reject unauthenticated calls missing apikey header."""
    with httpx.Client(timeout=15.0) as client:
        resp = client.get(f"{supabase_client.env.supabase_url}/rest/v1/{table}?select=id&limit=1")
    assert resp.status_code in (401, 403)


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-AUTH-01")
@pytest.mark.parametrize("case_name,body", _AUTH_NEG_CASES)
def test_staging_auth_negative_payloads(
    supabase_client: SupabaseQAClient, case_name: str, body: dict[str, str]
) -> None:
    """5 negative auth payload checks."""
    with httpx.Client(timeout=15.0) as client:
        resp = client.post(
            f"{supabase_client.env.supabase_url}/auth/v1/token?grant_type=password",
            headers={"apikey": supabase_client.env.publishable_key, "Content-Type": "application/json"},
            json=body,
        )
    assert resp.status_code in (400, 401, 422), f"Auth negative '{case_name}' returned HTTP {resp.status_code}"
