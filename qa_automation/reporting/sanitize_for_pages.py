"""Prepare and fail-closed secret-scan sanitized QA bundle for public GitHub Pages hosting.

STRICT SAFETY:
- Scrubs synthetic JWT test-ID fixtures and internal Supabase project refs.
- Runs strict post-scrub scan across every copied file; ABORTS on ANY match.
- Copies ONLY allowlisted summary HTML/MD reports + `.nojekyll`.
- Never copies raw security findings, credentials, private logs, or source code.
"""

from __future__ import annotations

import re
import shutil
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = PROJECT_ROOT / "qa_automation" / "reports" / "consolidated"
FALLBACK_SRC_DIR = PROJECT_ROOT / "qa_automation" / "reports" / "latest"
OUT_DIR = PROJECT_ROOT / "qa_automation" / "reports" / "public_pages_staging"

_ALLOWLIST = [
    "index.html",
    "dashboard.html",
    "report.html",
    "execution-report.html",
    "trends.html",
    "summary.md",
    "executive-summary.md",
    "requirements-traceability.md",
]

_SCRUB_JWT_PAT = re.compile(r"eyJ[A-Za-z0-9_-]{10,}(?:\.[A-Za-z0-9_-]{10,})?(?:\.[A-Za-z0-9_-]*)?")
_INTERNAL_REFS = {
    "nrjjzfsuajsxcfmxddor": "[prod-ref-redacted]",
    "apmdfqjbyujecrvvyvco": "[staging-ref-redacted]",
    "vzqwwravnqtcysnuucvl": "[legacy-ref-redacted]",
}

_FORBIDDEN_PATTERNS = [
    re.compile(r"sb_secret_[A-Za-z0-9_-]{8,}"),
    re.compile(r"eyJ[A-Za-z0-9_-]{10,}"),
    re.compile(r"service_role_key\s*[:=]"),
    re.compile(r"staging_test_accounts"),
    re.compile(r"prod_test_accounts"),
    re.compile(r"key\.properties"),
    re.compile(r"BEGIN .*PRIVATE KEY"),
    re.compile(r"SHILPHUB_PROD_TEST"),
    re.compile(r"nrjjzfsuajsxcfmxddor"),
    re.compile(r"apmdfqjbyujecrvvyvco"),
    re.compile(r"vzqwwravnqtcysnuucvl"),
]


def sanitize_public_text(text: str) -> str:
    cleaned = _SCRUB_JWT_PAT.sub("[SYNTHETIC_JWT_REDACTED]", text)
    for ref, replacement in _INTERNAL_REFS.items():
        cleaned = cleaned.replace(ref, replacement)
    return cleaned


def scan_text_for_secrets(text: str, filename: str) -> None:
    for pat in _FORBIDDEN_PATTERNS:
        if pat.search(text):
            raise RuntimeError(
                f"ABORT (fail-closed): Forbidden pattern '{pat.pattern}' detected in '{filename}'!"
            )


def build_sanitized_bundle(src: Path | None = None, dest: Path = OUT_DIR) -> list[str]:
    active_src = src if src is not None else (SRC_DIR if SRC_DIR.exists() else FALLBACK_SRC_DIR)
    if not active_src.exists():
        raise FileNotFoundError(f"Source report directory not found: {active_src}")
    if dest.exists():
        shutil.rmtree(dest)
    dest.mkdir(parents=True, exist_ok=True)

    copied: list[str] = []
    for name in _ALLOWLIST:
        p = active_src / name
        if not p.exists():
            continue
        raw = p.read_text(encoding="utf-8", errors="ignore")
        cleaned = sanitize_public_text(raw)
        scan_text_for_secrets(cleaned, name)
        (dest / name).write_text(cleaned, encoding="utf-8")
        copied.append(name)

    (dest / ".nojekyll").write_text("", encoding="utf-8")
    copied.append(".nojekyll")
    return copied


if __name__ == "__main__":
    files = build_sanitized_bundle()
    print(f"SANITIZED_BUNDLE_READY ({len(files)} files) -> {OUT_DIR}")
    for f in files:
        print(f"  - {f}")
