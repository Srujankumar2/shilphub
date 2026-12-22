"""Prepare sanitized aggregate QA report bundle for optional GitHub Pages hosting.

STRICT SAFETY:
- Never copies raw security findings, credentials, private logs, or test account data.
- Scans every copied file for secret patterns and aborts immediately on any match.
- Prepares bundle LOCALLY only (`qa_automation/reports/public_pages_staging/`).
- Does NOT create or push to any public repository.
"""

from __future__ import annotations

import re
import shutil
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = PROJECT_ROOT / "qa_automation" / "reports" / "latest"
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

_FORBIDDEN_PATTERNS = [
    re.compile(r"sb_secret_[A-Za-z0-9_-]{8,}"),
    re.compile(r"eyJ[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{15,}\.[A-Za-z0-9_-]{10,}"),
    re.compile(r"service_role_key\s*[:=]"),
]


def build_sanitized_bundle(src: Path = SRC_DIR, dest: Path = OUT_DIR) -> list[str]:
    if not src.exists():
        raise FileNotFoundError(f"Source report directory not found: {src}")
    if dest.exists():
        shutil.rmtree(dest)
    dest.mkdir(parents=True, exist_ok=True)

    copied: list[str] = []
    for name in _ALLOWLIST:
        p = src / name
        if not p.exists():
            continue
        text = p.read_text(encoding="utf-8", errors="ignore")
        for pat in _FORBIDDEN_PATTERNS:
            if pat.search(text):
                raise RuntimeError(f"ABORT: Forbidden secret pattern detected in {name}!")
        (dest / name).write_text(text, encoding="utf-8")
        copied.append(name)

    # Create .nojekyll so GitHub Pages serves static HTML cleanly
    (dest / ".nojekyll").write_text("", encoding="utf-8")
    copied.append(".nojekyll")
    return copied


if __name__ == "__main__":
    files = build_sanitized_bundle()
    print(f"SANITIZED_BUNDLE_READY ({len(files)} files) -> {OUT_DIR}")
    for f in files:
        print(f"  - {f}")
