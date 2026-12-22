"""Environment configuration and hard safety guards for ShilpHub QA Automation.

STRICT SAFETY RULES:
- Staging mode ABORTS IMMEDIATELY if the production project ref (`nrjjzfsuajsxcfmxddor`)
  or legacy project ref (`vzqwwravnqtcysnuucvl`) is detected anywhere in URL/env.
- Staging mode NEVER falls back to the production website (`shilphub.pages.dev`).
- Supports pure environment-variable configuration for GitHub-hosted runners
  (no gitignored local config files required on CI).
- Production mode is STRICTLY read-only (mutations, adversarial scans, and load tests abort).
"""

from __future__ import annotations

import json
import os
import re
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

PROJECT_ROOT = Path(__file__).resolve().parents[2]
QA_ROOT = Path(__file__).resolve().parents[1]

PROD_PROJECT_REF = "nrjjzfsuajsxcfmxddor"
STAGING_PROJECT_REF = "apmdfqjbyujecrvvyvco"
LEGACY_PROJECT_REF = "vzqwwravnqtcysnuucvl"

PROD_WEBSITE_URL = "https://shilphub.pages.dev"
PROD_DOWNLOAD_URL = "https://shilphub.pages.dev/download"
DEFAULT_STAGING_WEB_URL = "http://127.0.0.1:4173"
GITHUB_DOWNLOADS_API = (
    "https://api.github.com/repos/Srujankumar2/shilphub-downloads/releases/tags/v1.0.0"
)


class SafetyViolationError(RuntimeError):
    """Raised immediately when an environment safety guard is triggered."""


def sanitize_text(value: str | None) -> str:
    """Redact JWTs, secret API keys, and credential assignments from logs/reports."""
    if not value:
        return ""
    out = str(value)
    out = re.sub(r"sb_secret_[A-Za-z0-9_-]{8,}", "sb_secret_[REDACTED]", out)
    out = re.sub(
        r"eyJ[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{10,}",
        "[JWT_REDACTED]",
        out,
    )
    out = re.sub(
        r"(?i)(password|passwd|access_token|refresh_token|service_role_key)\s*([:=])\s*['\"]?[^\s'\",}]+",
        r"\1\2[REDACTED]",
        out,
    )
    return out


@dataclass(frozen=True)
class AccountCredential:
    role_key: str
    email: str
    password: str = field(repr=False)
    user_id: str | None = None


@dataclass(frozen=True)
class QAEnvironment:
    mode: str  # "staging" | "prod_readonly"
    supabase_url: str
    publishable_key: str = field(repr=False)
    website_url: str
    accounts: dict[str, AccountCredential] = field(repr=False)
    fixtures: dict[str, Any]
    allow_mutations: bool
    run_id: str

    @property
    def project_ref(self) -> str:
        m = re.search(r"https://([a-z0-9]+)\.supabase\.co", self.supabase_url)
        return m.group(1) if m else "unknown"

    def assert_mutation_allowed(self, action: str) -> None:
        if not self.allow_mutations or self.mode != "staging":
            raise SafetyViolationError(
                f"BLOCKED mutation '{action}' in mode='{self.mode}' (project={self.project_ref}). "
                "Mutations are strictly allowed on staging only."
            )
        if PROD_PROJECT_REF in self.supabase_url or LEGACY_PROJECT_REF in self.supabase_url:
            raise SafetyViolationError(
                f"ABORT: Production or legacy URL detected during mutation '{action}'."
            )


def _load_json(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8-sig"))


def _parse_accounts(raw: dict[str, Any]) -> tuple[dict[str, AccountCredential], dict[str, Any]]:
    accounts: dict[str, AccountCredential] = {}
    fixtures: dict[str, Any] = {}
    for key, val in raw.items():
        if key == "fixtures" and isinstance(val, dict):
            fixtures = val
            continue
        if isinstance(val, dict) and val.get("email") and val.get("password"):
            accounts[key] = AccountCredential(
                role_key=key,
                email=str(val["email"]),
                password=str(val["password"]),
                user_id=val.get("id") or val.get("user_id"),
            )
    return accounts, fixtures


def load_environment(mode: str | None = None, run_id: str | None = None) -> QAEnvironment:
    """Load and safety-validate the target QA environment (env vars first, local file fallback)."""
    selected = (mode or os.getenv("SHILPHUB_QA_ENV") or "staging").strip().lower()
    active_run_id = run_id or os.getenv("SHILPHUB_QA_RUN_ID") or "manual"

    if selected == "staging":
        env_file = PROJECT_ROOT / "config" / "env.staging.json"
        cfg: dict[str, Any] = _load_json(env_file) if env_file.exists() else {}

        url = (os.getenv("SHILPHUB_STAGING_URL") or str(cfg.get("SUPABASE_URL", ""))).strip()
        key = (
            os.getenv("SHILPHUB_STAGING_PUBLISHABLE_KEY")
            or str(cfg.get("SUPABASE_PUBLISHABLE_KEY", ""))
        ).strip()

        if not url or not key:
            raise SafetyViolationError(
                "ABORT: Staging configuration missing. Set SHILPHUB_STAGING_URL and "
                "SHILPHUB_STAGING_PUBLISHABLE_KEY (or provide gitignored config/env.staging.json)."
            )

        # HARD SAFETY GUARD — abort immediately on prod or legacy refs!
        if PROD_PROJECT_REF in url or PROD_PROJECT_REF in os.getenv("SUPABASE_URL", ""):
            raise SafetyViolationError(
                f"ABORT: Production project ref '{PROD_PROJECT_REF}' detected in staging mode!"
            )
        if LEGACY_PROJECT_REF in url:
            raise SafetyViolationError(
                f"ABORT: Legacy project ref '{LEGACY_PROJECT_REF}' detected in staging mode!"
            )
        if STAGING_PROJECT_REF not in url:
            raise SafetyViolationError(
                f"ABORT: Expected staging project ref '{STAGING_PROJECT_REF}', got '{url}'."
            )
        if key.startswith("sb_secret_") or "service_role" in key:
            raise SafetyViolationError(
                "ABORT: Secret/service_role key must NEVER be passed as publishable key!"
            )

        # Never fall back to production website in staging mode.
        staging_web = (
            os.getenv("SHILPHUB_STAGING_WEB_URL") or DEFAULT_STAGING_WEB_URL
        ).strip().rstrip("/")
        if "shilphub.pages.dev" in staging_web.lower():
            raise SafetyViolationError(
                f"ABORT: Production website URL '{staging_web}' is not allowed in staging mode."
            )

        # Accounts: prefer env JSON secret (for CI runners), fallback to gitignored local file.
        accounts: dict[str, AccountCredential] = {}
        fixtures: dict[str, Any] = {}
        env_accounts_json = os.getenv("SHILPHUB_STAGING_ACCOUNTS_JSON", "").strip()
        if env_accounts_json:
            accounts, fixtures = _parse_accounts(json.loads(env_accounts_json))
        else:
            acc_file = PROJECT_ROOT / "config" / "staging_test_accounts.json"
            if acc_file.exists():
                accounts, fixtures = _parse_accounts(_load_json(acc_file))

        return QAEnvironment(
            mode="staging",
            supabase_url=url.rstrip("/"),
            publishable_key=key,
            website_url=staging_web,
            accounts=accounts,
            fixtures=fixtures,
            allow_mutations=True,
            run_id=active_run_id,
        )

    if selected in ("prod_readonly", "prod-smoke", "production_readonly"):
        env_file = PROJECT_ROOT / "config" / "env.json"
        cfg = _load_json(env_file) if env_file.exists() else {}
        url = (os.getenv("SHILPHUB_PROD_URL") or str(cfg.get("SUPABASE_URL", ""))).strip()
        key = (
            os.getenv("SHILPHUB_PROD_PUBLISHABLE_KEY")
            or str(cfg.get("SUPABASE_PUBLISHABLE_KEY", ""))
        ).strip()
        if key.startswith("sb_secret_"):
            raise SafetyViolationError("ABORT: Refusing to use sb_secret_ key in QA suite.")
        return QAEnvironment(
            mode="prod_readonly",
            supabase_url=url.rstrip("/") if url else f"https://{PROD_PROJECT_REF}.supabase.co",
            publishable_key=key,
            website_url=PROD_WEBSITE_URL,
            accounts={},
            fixtures={},
            allow_mutations=False,
            run_id=active_run_id,
        )

    raise SafetyViolationError(
        f"Unsupported QA mode '{selected}'. Use 'staging' or 'prod_readonly'."
    )
