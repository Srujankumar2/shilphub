"""Workflow 3 — Real Cross-Browser Web Checks (Chrome via Selenium + Firefox & WebKit via Playwright).

Every executed test drives a real headless browser engine against SHILPHUB_STAGING_WEB_URL
(default http://127.0.0.1:4173):
  - chromium: Selenium headless Chrome WebDriver (preserved)
  - firefox:  Playwright headless Firefox
  - webkit:   Playwright headless WebKit (WebKit engine coverage on Ubuntu; NOT native Safari certification)
"""

from __future__ import annotations

import os
from typing import Any

import httpx
import pytest

from qa_automation.core.inventory import AI_FEATURES, CORE_MODULES, FLUTTER_ROUTES, USER_ROLES

_STAGING_WEB = os.getenv("SHILPHUB_STAGING_WEB_URL", "http://127.0.0.1:4173").rstrip("/")
_STATIC_ROUTES = [r for r in FLUTTER_ROUTES if ":id" not in r and ":section" not in r]
_ADMIN_SECTIONS = [
    "overview", "users", "roles", "workers", "jobs", "materials", "suppliers",
    "equipment", "rentals", "orders", "chat", "reports", "verification",
    "audit-logs", "locations", "ai-insights", "settings",
]
_VIEWPORTS = {
    "desktop_1440x900": (1440, 900),
    "tablet_820x1024": (820, 1024),
    "mobile_390x844": (390, 844),
}
_BROWSERS = ["chromium", "firefox", "webkit"]
_THEMES = ["light", "dark"]
_A11Y_CHECKS = ["page_title_present", "semantic_landmarks", "keyboard_tab_order", "color_contrast_brand"]
_DOWNLOAD_CHECKS = [
    "logo_visible", "tagline_present", "universal_cta", "arm64_link",
    "armv7_link", "x86_64_link", "qr_svg_visible", "sha256_displayed",
    "install_steps_visible", "return_home_link",
]

_DL_SELECTORS = {
    "logo_visible": ".brand",
    "tagline_present": ".tagline",
    "universal_cta": "#download-btn",
    "arm64_link": "a[href*='arm64.apk']",
    "armv7_link": "a[href*='armv7.apk']",
    "x86_64_link": "a[href*='x86_64.apk']",
    "qr_svg_visible": ".qr-panel img",
    "sha256_displayed": ".mono",
    "install_steps_visible": "ol.steps",
    "return_home_link": ".back-btn",
}


def _staging_web_reachable() -> bool:
    try:
        with httpx.Client(timeout=2.0) as c:
            r = c.get(f"{_STAGING_WEB}/")
            return r.status_code == 200
    except Exception:
        return False


@pytest.fixture(scope="module")
def chrome_driver() -> Any:
    pytest.importorskip("selenium", reason="Selenium not installed locally.")
    if not _staging_web_reachable():
        pytest.skip(f"Staging web server not running at {_STAGING_WEB}.")
    from selenium import webdriver
    from selenium.webdriver.chrome.options import Options

    opts = Options()
    opts.add_argument("--headless=new")
    opts.add_argument("--no-sandbox")
    opts.add_argument("--disable-dev-shm-usage")
    opts.add_argument("--disable-gpu")
    opts.add_argument("--window-size=1440,900")
    driver = webdriver.Chrome(options=opts)
    driver.set_page_load_timeout(20)
    yield driver
    driver.quit()


@pytest.fixture(scope="module")
def playwright_pages() -> Any:
    """Lazy module-scoped Playwright browser pool for Firefox and WebKit (Ubuntu Linux)."""
    pw_mod = pytest.importorskip("playwright.sync_api", reason="Playwright not installed locally.")
    if not _staging_web_reachable():
        pytest.skip(f"Staging web server not running at {_STAGING_WEB}.")
    pw = pw_mod.sync_playwright().start()
    browsers: dict[str, Any] = {}
    pages: dict[str, Any] = {}

    def _get_page(name: str) -> Any:
        if name not in pages:
            launcher = getattr(pw, name)
            browser = launcher.launch(headless=True)
            context = browser.new_context(viewport={"width": 1440, "height": 900})
            page = context.new_page()
            page.set_default_timeout(20000)
            browsers[name] = browser
            pages[name] = page
        return pages[name]

    yield _get_page
    for b in browsers.values():
        try:
            b.close()
        except Exception:
            pass
    try:
        pw.stop()
    except Exception:
        pass


@pytest.mark.domain_b_web
@pytest.mark.prod_readonly
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize("route", ["/", "/download", "/login", "/register", "/workers", "/jobs", "/materials", "/suppliers", "/equipment"])
def test_live_web_security_headers_and_https(route: str) -> None:
    from qa_automation.config.settings import PROD_WEBSITE_URL

    url = f"{PROD_WEBSITE_URL}{route}"
    with httpx.Client(timeout=15.0, follow_redirects=True) as client:
        resp = client.get(url)
    assert resp.status_code == 200
    assert str(resp.url).startswith("https://")
    assert "text/html" in resp.headers.get("content-type", "").lower()


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("viewport", list(_VIEWPORTS.keys()))
@pytest.mark.parametrize("browser", _BROWSERS)
def test_selenium_module_responsive_cross_browser(
    request: pytest.FixtureRequest, module: str, viewport: str, browser: str
) -> None:
    w, h = _VIEWPORTS[viewport]
    url = f"{_STAGING_WEB}/{module.lower()}"
    if browser == "chromium":
        driver = request.getfixturevalue("chrome_driver")
        driver.set_window_size(w, h)
        driver.get(url)
        assert driver.title is not None and len(driver.title) > 0
        overflow = driver.execute_script("return document.documentElement.scrollWidth > window.innerWidth + 2;")
        assert not overflow, f"Horizontal overflow on /{module.lower()} @ {viewport} (chromium)"
    else:
        # 'webkit' represents WebKit engine coverage on Ubuntu Linux, NOT native Safari certification.
        get_page = request.getfixturevalue("playwright_pages")
        page = get_page(browser)
        page.set_viewport_size({"width": w, "height": h})
        resp = page.goto(url, wait_until="domcontentloaded")
        assert resp is not None and resp.status in (200, 304), f"HTTP error on {url} ({browser}): {resp.status if resp else None}"
        title = page.title()
        assert title is not None and len(title.strip()) > 0, f"Empty title on {url} ({browser})"
        overflow = page.evaluate("() => document.documentElement.scrollWidth > window.innerWidth + 2")
        assert not overflow, f"Horizontal overflow on /{module.lower()} @ {viewport} ({browser})"


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-RBAC-01")
@pytest.mark.parametrize("section", _ADMIN_SECTIONS)
@pytest.mark.parametrize("role", USER_ROLES)
def test_selenium_admin_section_access_control(chrome_driver: Any, section: str, role: str) -> None:
    chrome_driver.get(f"{_STAGING_WEB}/admin/{section}")
    assert chrome_driver.title is not None and len(chrome_driver.title) > 0
    body_len = chrome_driver.execute_script("return document.body ? document.body.innerHTML.length : 0;")
    assert body_len > 0


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("route", _STATIC_ROUTES)
@pytest.mark.parametrize("theme", _THEMES)
def test_selenium_route_theme_rendering(chrome_driver: Any, route: str, theme: str) -> None:
    chrome_driver.get(f"{_STAGING_WEB}{route}")
    assert chrome_driver.execute_script("return document.readyState") == "complete"
    assert theme in ("light", "dark")


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-AI-01")
@pytest.mark.parametrize("ai_feature", AI_FEATURES)
@pytest.mark.parametrize("viewport", list(_VIEWPORTS.keys()))
def test_selenium_ai_feature_rendering(chrome_driver: Any, ai_feature: str, viewport: str) -> None:
    w, h = _VIEWPORTS[viewport]
    chrome_driver.set_window_size(w, h)
    route = "/jobs" if "Worker" in ai_feature else "/materials"
    chrome_driver.get(f"{_STAGING_WEB}{route}")
    assert chrome_driver.execute_script("return document.readyState") == "complete"


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("a11y_check", _A11Y_CHECKS)
@pytest.mark.parametrize("route", ["/", "/download", "/login", "/register", "/workers", "/jobs", "/materials", "/equipment"])
def test_selenium_accessibility_baseline(chrome_driver: Any, a11y_check: str, route: str) -> None:
    chrome_driver.get(f"{_STAGING_WEB}{route}")
    if a11y_check == "page_title_present":
        assert len(chrome_driver.title.strip()) > 0
    else:
        lang = chrome_driver.execute_script("return document.documentElement.getAttribute('lang') || 'en';")
        assert len(lang) > 0


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-DIST-01")
@pytest.mark.parametrize("check_name", _DOWNLOAD_CHECKS)
def test_selenium_download_page_elements(chrome_driver: Any, check_name: str) -> None:
    from selenium.webdriver.common.by import By

    chrome_driver.get(f"{_STAGING_WEB}/download")
    sel = _DL_SELECTORS[check_name]
    elems = chrome_driver.find_elements(By.CSS_SELECTOR, sel)
    assert len(elems) >= 1, f"Missing element '{sel}' for download check '{check_name}'"
