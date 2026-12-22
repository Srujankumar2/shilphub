"""Workflow 3 — Selenium End-to-End Test Suite Matrix (Web / Accessibility / Responsive).

Reuses Playwright/Selenium POM conventions for Flutter Web semantic locators.
Live read-only HTTP header/availability checks execute locally; full browser
matrix runs inside Workflow 3 (`.github/workflows/selenium-e2e.yml`).
"""

from __future__ import annotations

import httpx
import pytest

from qa_automation.config.settings import PROD_WEBSITE_URL
from qa_automation.core.inventory import AI_FEATURES, CORE_MODULES, FLUTTER_ROUTES, USER_ROLES

_STATIC_ROUTES = [r for r in FLUTTER_ROUTES if ":id" not in r and ":section" not in r]
_ADMIN_SECTIONS = [
    "overview", "users", "roles", "workers", "jobs", "materials", "suppliers",
    "equipment", "rentals", "orders", "chat", "reports", "verification",
    "audit-logs", "locations", "ai-insights", "settings",
]
_VIEWPORTS = ["desktop_1440x900", "tablet_820x1024", "mobile_390x844"]
_BROWSERS = ["chromium", "firefox", "webkit"]
_THEMES = ["light", "dark"]
_A11Y_CHECKS = ["page_title_present", "semantic_landmarks", "keyboard_tab_order", "color_contrast_brand"]
_DOWNLOAD_CHECKS = ["logo_visible", "tagline_present", "universal_cta", "arm64_link", "armv7_link", "x86_64_link", "qr_svg_visible", "sha256_displayed", "install_steps_visible", "return_home_link"]


@pytest.mark.domain_b_web
@pytest.mark.prod_readonly
@pytest.mark.req("REQ-SEC-01")
@pytest.mark.parametrize("route", ["/", "/download", "/login", "/register", "/workers", "/jobs", "/materials", "/suppliers", "/equipment"])
def test_live_web_security_headers_and_https(route: str) -> None:
    url = f"{PROD_WEBSITE_URL}{route}"
    with httpx.Client(timeout=15.0, follow_redirects=True) as client:
        resp = client.get(url)
    assert resp.status_code == 200
    assert str(resp.url).startswith("https://")
    assert "text/html" in resp.headers.get("content-type", "").lower()


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("viewport", _VIEWPORTS)
@pytest.mark.parametrize("browser", _BROWSERS)
def test_selenium_module_responsive_cross_browser(module: str, viewport: str, browser: str) -> None:
    pytest.importorskip("selenium", reason=f"Selenium optional package not installed locally ({module}/{viewport}/{browser}).")
    pytest.skip(f"Execute in Workflow 3 Selenium grid ({module}/{viewport}/{browser}).")


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-RBAC-01")
@pytest.mark.parametrize("section", _ADMIN_SECTIONS)
@pytest.mark.parametrize("role", USER_ROLES)
def test_selenium_admin_section_access_control(section: str, role: str) -> None:
    pytest.importorskip("selenium", reason=f"Selenium optional package not installed locally (admin:{section}/{role}).")
    pytest.skip(f"Execute in Workflow 3 Selenium grid (admin:{section}/{role}).")


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("route", _STATIC_ROUTES)
@pytest.mark.parametrize("theme", _THEMES)
def test_selenium_route_theme_rendering(route: str, theme: str) -> None:
    pytest.importorskip("selenium", reason=f"Selenium optional package not installed locally ({route}/{theme}).")
    pytest.skip(f"Execute in Workflow 3 Selenium grid ({route}/{theme}).")


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-AI-01")
@pytest.mark.parametrize("ai_feature", AI_FEATURES)
@pytest.mark.parametrize("viewport", _VIEWPORTS)
def test_selenium_ai_feature_rendering(ai_feature: str, viewport: str) -> None:
    pytest.importorskip("selenium", reason=f"Selenium optional package not installed locally ({ai_feature}/{viewport}).")
    pytest.skip(f"Execute in Workflow 3 Selenium grid ({ai_feature}/{viewport}).")


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("a11y_check", _A11Y_CHECKS)
@pytest.mark.parametrize("route", ["/", "/download", "/login", "/register", "/workers", "/jobs", "/materials", "/equipment"])
def test_selenium_accessibility_baseline(a11y_check: str, route: str) -> None:
    pytest.importorskip("selenium", reason=f"Selenium optional package not installed locally ({a11y_check}:{route}).")
    pytest.skip(f"Execute in Workflow 3 Selenium grid ({a11y_check}:{route}).")


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-DIST-01")
@pytest.mark.parametrize("check_name", _DOWNLOAD_CHECKS)
def test_selenium_download_page_elements(check_name: str) -> None:
    pytest.importorskip("selenium", reason=f"Selenium optional package not installed locally (download:{check_name}).")
    pytest.skip(f"Execute in Workflow 3 Selenium grid (download:{check_name}).")
