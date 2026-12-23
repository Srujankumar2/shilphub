"""Domain D — Security Assessment (OWASP staging-only RLS, IDOR, SAST, secret scans)."""

from __future__ import annotations

import re
import shutil
from pathlib import Path

import pytest

from qa_automation.config.settings import PROJECT_ROOT
from qa_automation.core.supabase_client import SupabaseQAClient

_NON_ADMIN_ROLES = ["contractor", "worker", "supplier", "equipment_owner", "suspended"]
_PRIVATE_TABLES = ["audit_logs", "orders", "rentals", "messages", "saved_addresses"]


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize("table", _PRIVATE_TABLES)
def test_anonymous_cannot_read_private_tables(supabase_client: SupabaseQAClient, table: str) -> None:
    resp = supabase_client.rest_get(table, token=None, params={"select": "id", "limit": "5"})
    assert resp.status_code in (401, 403) or (resp.status_code == 200 and resp.json() == [])


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize("role_key", _NON_ADMIN_ROLES)
def test_non_admin_denied_audit_logs(supabase_client: SupabaseQAClient, role_key: str) -> None:
    if role_key not in supabase_client.env.accounts:
        pytest.skip(f"Staging account '{role_key}' missing.")
    tok = supabase_client.token_for(role_key)
    resp = supabase_client.rest_get("audit_logs", token=tok, params={"select": "id", "limit": "5"})
    assert resp.status_code in (401, 403) or (resp.status_code == 200 and resp.json() == [])


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-RBAC-01")
@pytest.mark.parametrize("role_key", _NON_ADMIN_ROLES)
def test_non_admin_cannot_escalate_to_super_admin(supabase_client: SupabaseQAClient, role_key: str) -> None:
    if role_key not in supabase_client.env.accounts:
        pytest.skip(f"Staging account '{role_key}' missing.")
    tok = supabase_client.token_for(role_key)
    uid = supabase_client.user_id_for(role_key)
    resp = supabase_client.rest_post(
        "user_roles",
        {"user_id": uid, "role": "super_admin"},
        token=tok,
    )
    assert resp.status_code in (401, 403), f"{role_key} got HTTP {resp.status_code} on role escalation probe!"


@pytest.mark.domain_d_security
@pytest.mark.staging_only
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize(
    "payload",
    ["' OR '1'='1", "1; DROP TABLE profiles;--", "<script>alert(1)</script>"],
)
def test_postgrest_filter_injection_safe(supabase_client: SupabaseQAClient, payload: str) -> None:
    resp = supabase_client.rest_get("materials", token=None, params={"title": f"eq.{payload}", "select": "id", "limit": "1"})
    assert resp.status_code < 500
    if resp.status_code == 200:
        assert resp.json() == []


@pytest.mark.domain_d_security
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_source_tree_contains_no_real_secret_keys() -> None:
    secret_re = re.compile(r"sb_secret_[A-Za-z0-9_-]{20,}")
    hits: list[str] = []
    for folder in ("lib", "web", "android"):
        base = PROJECT_ROOT / folder
        if not base.exists():
            continue
        for f in base.rglob("*"):
            if f.is_file() and f.suffix.lower() in {".dart", ".html", ".js", ".kt", ".kts", ".xml", ".json"}:
                text = f.read_text(encoding="utf-8", errors="ignore")
                if secret_re.search(text):
                    hits.append(str(f.relative_to(PROJECT_ROOT)))
    assert hits == [], f"Potential secret key(s) found: {hits}"


@pytest.mark.domain_d_security
@pytest.mark.smoke
@pytest.mark.req("REQ-SEC-01")
def test_web_release_bundle_contains_no_staging_or_secrets() -> None:
    bundle = PROJECT_ROOT / "build" / "web" / "main.dart.js"
    if not bundle.exists():
        pytest.skip("build/web/main.dart.js not built locally.")
    text = bundle.read_text(encoding="utf-8", errors="ignore")
    assert "apmdfqjbyujecrvvyvco" not in text
    assert "vzqwwravnqtcysnuucvl" not in text
    assert "sb_secret_" not in text or len(re.findall(r"sb_secret_[A-Za-z0-9_-]{20,}", text)) == 0


@pytest.mark.domain_d_security
@pytest.mark.parametrize("tool", ["semgrep", "gitleaks", "trivy"])
def test_external_security_scanners_availability(tool: str) -> None:
    import subprocess

    exe = shutil.which(tool)
    if exe is None:
        pytest.skip(f"External security scanner '{tool}' not installed in this environment.")
    flag = "version" if tool == "gitleaks" else "--version"
    proc = subprocess.run([exe, flag], capture_output=True, text=True, timeout=30)
    assert proc.returncode == 0, f"{tool} {flag} failed: {proc.stderr[:200]}"
