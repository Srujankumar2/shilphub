"""Prepare and fail-closed secret-scan sanitized QA bundle for public GitHub Pages hosting.

STRICT SAFETY:
- Scrubs synthetic JWT test-ID fixtures and internal Supabase project refs.
- Runs strict post-scrub scan across every copied file; ABORTS on ANY match.
- Copies ONLY allowlisted summary HTML/MD reports + `.nojekyll`.
- Never copies raw security findings, credentials, private logs, or source code.
"""

from __future__ import annotations

import json
import re
import shutil
from pathlib import Path

REQUIRED_DOMAINS = {
    "Domain A - Mobile",
    "Domain B - Web",
    "Domain D - Security",
    "Domain E - Performance",
}
DEFAULT_MIN_INVENTORY = 1200


def validate_completeness(
    results_json_path: Path, min_inventory: int = DEFAULT_MIN_INVENTORY
) -> dict[str, object]:
    """Fail-closed completeness gate: prevent safety-only/partial reports from replacing public dashboard."""
    if not results_json_path.exists():
        raise RuntimeError(
            f"ABORT (completeness gate): Missing execution results file: {results_json_path}"
        )
    data = json.loads(results_json_path.read_text(encoding="utf-8"))
    results = data.get("results", []) if isinstance(data, dict) else data
    total = len(results)
    if total < min_inventory:
        raise RuntimeError(
            f"ABORT (completeness gate): Report has only {total} test records "
            f"(minimum required: {min_inventory}). Refusing to overwrite comprehensive public dashboard."
        )
    domains = {str(r.get("domain", "")) for r in results}
    missing = sorted(REQUIRED_DOMAINS - domains)
    if missing:
        raise RuntimeError(
            f"ABORT (completeness gate): Missing required workflow domain(s): {missing}."
        )
    return {"total_records": total, "domains": sorted(domains)}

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


def build_sanitized_bundle(
    src: Path | None = None,
    dest: Path = OUT_DIR,
    *,
    enforce_completeness: bool = False,
    min_inventory: int = DEFAULT_MIN_INVENTORY,
) -> list[str]:
    active_src = src if src is not None else (SRC_DIR if SRC_DIR.exists() else FALLBACK_SRC_DIR)
    if not active_src.exists():
        raise FileNotFoundError(f"Source report directory not found: {active_src}")
    if enforce_completeness:
        validate_completeness(active_src / "execution-results.json", min_inventory=min_inventory)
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
    import argparse

    parser = argparse.ArgumentParser(description="Build & scan sanitized public QA Pages bundle")
    parser.add_argument("--src", default="", help="Optional source report directory")
    parser.add_argument("--enforce-completeness", action="store_true", help="Fail closed if < 1,200 tests or missing primary domain")
    parser.add_argument("--min-inventory", type=int, default=DEFAULT_MIN_INVENTORY)
    args = parser.parse_args()
    src_path = Path(args.src) if args.src else None
    files = build_sanitized_bundle(
        src=src_path,
        enforce_completeness=args.enforce_completeness,
        min_inventory=args.min_inventory,
    )
    print(f"SANITIZED_BUNDLE_READY ({len(files)} files) -> {OUT_DIR}")
    for f in files:
        print(f"  - {f}")
