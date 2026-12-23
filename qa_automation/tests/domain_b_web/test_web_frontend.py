"""Domain B — Web Frontend (read-only live checks + distribution & QR validation)."""

from __future__ import annotations

import httpx
import pytest

from qa_automation.config.settings import (
    GITHUB_DOWNLOADS_API,
    PROD_DOWNLOAD_URL,
    PROD_WEBSITE_URL,
    PROJECT_ROOT,
)
from qa_automation.core.inventory import FLUTTER_ROUTES

_STATIC_ROUTES = [
    r for r in FLUTTER_ROUTES if ":id" not in r and ":section" not in r
]


@pytest.mark.domain_b_web
@pytest.mark.prod_readonly
@pytest.mark.smoke
@pytest.mark.parametrize("route", _STATIC_ROUTES)
def test_live_website_spa_routes_return_200(route: str) -> None:
    url = f"{PROD_WEBSITE_URL}{route}"
    with httpx.Client(timeout=15.0, follow_redirects=True) as client:
        resp = client.get(url)
    assert resp.status_code == 200, f"{url} returned HTTP {resp.status_code}"
    assert "text/html" in resp.headers.get("content-type", "").lower()


@pytest.mark.domain_b_web
@pytest.mark.prod_readonly
@pytest.mark.smoke
@pytest.mark.req("REQ-DIST-01")
def test_official_download_page_contains_all_apk_links() -> None:
    with httpx.Client(timeout=15.0, follow_redirects=True) as client:
        resp = client.get(PROD_DOWNLOAD_URL)
    assert resp.status_code == 200
    body = resp.text
    assert "Connecting Construction. Building Together." in body
    assert "ShilpHub-v1.0.0-universal.apk" in body
    assert "ShilpHub-v1.0.0-arm64.apk" in body
    assert "ShilpHub-v1.0.0-armv7.apk" in body
    assert "ShilpHub-v1.0.0-x86_64.apk" in body
    assert "ShilpHub_Download_QR.svg" in body
    assert "CD69EC4408C83274590494DDBE44DF93CDF0348E73D607E690B46A546B1C1326" in body


@pytest.mark.domain_b_web
@pytest.mark.prod_readonly
@pytest.mark.req("REQ-DIST-01")
def test_live_qr_svg_and_png_assets_served() -> None:
    with httpx.Client(timeout=15.0, follow_redirects=True) as client:
        svg = client.get(f"{PROD_DOWNLOAD_URL}/ShilpHub_Download_QR.svg")
        png = client.get(f"{PROD_DOWNLOAD_URL}/ShilpHub_Download_QR.png")
    assert svg.status_code == 200
    assert "image/svg+xml" in svg.headers.get("content-type", "").lower()
    assert png.status_code == 200
    assert "image/png" in png.headers.get("content-type", "").lower()


@pytest.mark.domain_b_web
@pytest.mark.prod_readonly
@pytest.mark.req("REQ-DIST-01")
def test_github_public_release_has_five_assets_and_no_staging() -> None:
    import os
    import time

    headers: dict[str, str] = {
        "User-Agent": "ShilpHub-QA/1.0",
        "Accept": "application/vnd.github+json",
    }
    gh_token = (os.getenv("GITHUB_TOKEN") or "").strip()
    if gh_token:
        headers["Authorization"] = f"Bearer {gh_token}"

    resp: httpx.Response | None = None
    with httpx.Client(timeout=15.0) as client:
        for attempt in range(3):
            resp = client.get(GITHUB_DOWNLOADS_API, headers=headers)
            is_rate_limit = resp.status_code in (403, 429) and (
                resp.headers.get("x-ratelimit-remaining") == "0"
                or "rate limit" in resp.text.lower()
                or resp.status_code == 429
            )
            if (is_rate_limit or resp.status_code >= 500) and attempt < 2:
                retry_after = resp.headers.get("retry-after", "")
                delay = min(int(retry_after), 10) if retry_after.isdigit() else (2 ** (attempt + 1))
                time.sleep(delay)
                continue
            break

    assert resp is not None
    assert resp.status_code == 200, (
        f"GitHub release API returned HTTP {resp.status_code} "
        f"(x-ratelimit-remaining={resp.headers.get('x-ratelimit-remaining', 'unknown')})"
    )
    data = resp.json()
    names = {a["name"] for a in data.get("assets", [])}
    expected = {
        "ShilpHub-v1.0.0-universal.apk",
        "ShilpHub-v1.0.0-arm64.apk",
        "ShilpHub-v1.0.0-armv7.apk",
        "ShilpHub-v1.0.0-x86_64.apk",
        "SHA256SUMS.txt",
    }
    assert expected.issubset(names)
    assert not any("staging" in n.lower() for n in names)
    assert not any("debug" in n.lower() for n in names)


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-DIST-01")
def test_local_qr_distribution_assets_exist() -> None:
    dist = PROJECT_ROOT / "distribution"
    assert (dist / "ShilpHub_Download_QR.png").exists()
    assert (dist / "ShilpHub_Download_QR.svg").exists()
    assert (dist / "ShilpHub_Download_Poster.pdf").exists()


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("browser", ["chromium", "firefox", "webkit"])
def test_cross_browser_playwright_suite_availability(browser: str) -> None:
    """Launch real headless Playwright browser against staging Flutter Web.

    Note: 'webkit' provides WebKit engine coverage on Ubuntu Linux, not native Safari certification.
    """
    import os

    pw_mod = pytest.importorskip(
        "playwright.sync_api",
        reason=f"Python playwright optional package not installed locally ({browser} runs in CI).",
    )
    staging_web = os.getenv("SHILPHUB_STAGING_WEB_URL", "http://127.0.0.1:4173").rstrip("/")
    try:
        with httpx.Client(timeout=2.0) as client:
            if client.get(f"{staging_web}/").status_code != 200:
                pytest.skip(f"Staging web server not returning 200 at {staging_web}.")
    except Exception:
        pytest.skip(f"Staging web server not running at {staging_web}.")

    with pw_mod.sync_playwright() as pw:
        b = getattr(pw, browser).launch(headless=True)
        try:
            page = b.new_page(viewport={"width": 1280, "height": 800})
            resp = page.goto(f"{staging_web}/", wait_until="domcontentloaded", timeout=20000)
            assert resp is not None and resp.status == 200
            assert page.evaluate("() => document.readyState") in ("interactive", "complete")
            assert len((page.title() or "").strip()) > 0
        finally:
            b.close()
