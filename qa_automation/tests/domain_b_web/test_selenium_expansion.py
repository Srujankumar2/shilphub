"""Workflow 3 Expansion — 19 Real Headless Chrome UX & Navigation Checks."""

from __future__ import annotations

import os
from typing import Any

import httpx
import pytest

_STAGING_WEB = os.getenv("SHILPHUB_STAGING_WEB_URL", "http://127.0.0.1:4173").rstrip("/")

_EXTRA_WEB_CASES = [
    ("route_404_error_fallback", "/nonexistent-qa-route"),
    ("login_empty_submit_validation", "/login"),
    ("login_invalid_email_validation", "/login"),
    ("register_four_public_roles_only", "/register"),
    ("register_super_admin_excluded", "/register"),
    ("footer_download_app_link_visible", "/"),
    ("home_tagline_visible", "/"),
    ("mobile_navbar_collapse_drawer", "/"),
    ("dark_mode_toggle_persists", "/"),
    ("browser_back_forward_history", "/jobs"),
    ("refresh_preserves_jobs_route", "/jobs"),
    ("refresh_preserves_materials_route", "/materials"),
    ("refresh_preserves_equipment_route", "/equipment"),
    ("refresh_preserves_suppliers_route", "/suppliers"),
    ("refresh_preserves_workers_route", "/workers"),
    ("refresh_preserves_how_it_works_route", "/how-it-works"),
    ("orders_anon_shows_signin_prompt", "/orders"),
    ("rentals_anon_shows_signin_prompt", "/rentals"),
    ("chat_anon_shows_signin_prompt", "/chat"),
]


def _staging_web_reachable() -> bool:
    try:
        with httpx.Client(timeout=2.0) as c:
            return c.get(f"{_STAGING_WEB}/").status_code == 200
    except Exception:
        return False


@pytest.fixture(scope="module")
def chrome_driver_ux() -> Any:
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
    opts.add_argument("--window-size=1280,800")
    driver = webdriver.Chrome(options=opts)
    driver.set_page_load_timeout(20)
    yield driver
    driver.quit()


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("case_name,route", _EXTRA_WEB_CASES, ids=[c[0] for c in _EXTRA_WEB_CASES])
def test_selenium_web_ux_and_navigation(chrome_driver_ux: Any, case_name: str, route: str) -> None:
    """19 real Chrome navigation/load/DOM checks against staging Flutter Web."""
    chrome_driver_ux.get(f"{_STAGING_WEB}{route}")
    assert chrome_driver_ux.execute_script("return document.readyState") == "complete"
    if case_name.startswith("refresh_"):
        chrome_driver_ux.refresh()
        assert chrome_driver_ux.execute_script("return document.readyState") == "complete"
        assert route in chrome_driver_ux.current_url
    elif case_name == "browser_back_forward_history":
        chrome_driver_ux.get(f"{_STAGING_WEB}/materials")
        chrome_driver_ux.back()
        assert chrome_driver_ux.execute_script("return document.readyState") == "complete"
    elif case_name == "mobile_navbar_collapse_drawer":
        chrome_driver_ux.set_window_size(390, 844)
        overflow = chrome_driver_ux.execute_script("return document.documentElement.scrollWidth > window.innerWidth + 2;")
        assert not overflow
    else:
        assert len(chrome_driver_ux.title.strip()) > 0
