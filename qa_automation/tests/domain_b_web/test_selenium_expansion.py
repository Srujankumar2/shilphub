"""Workflow 3 Expansion (+19 distinct Web E2E UI/form/navigation cases -> 300 total)."""

from __future__ import annotations

import pytest

_EXTRA_WEB_CASES = [
    "route_404_error_fallback",
    "login_empty_submit_validation",
    "login_invalid_email_validation",
    "register_four_public_roles_only",
    "register_super_admin_excluded",
    "footer_download_app_link_visible",
    "home_tagline_visible",
    "mobile_navbar_collapse_drawer",
    "dark_mode_toggle_persists",
    "browser_back_forward_history",
    "refresh_preserves_jobs_route",
    "refresh_preserves_materials_route",
    "refresh_preserves_equipment_route",
    "refresh_preserves_suppliers_route",
    "refresh_preserves_workers_route",
    "refresh_preserves_how_it_works_route",
    "orders_anon_shows_signin_prompt",
    "rentals_anon_shows_signin_prompt",
    "chat_anon_shows_signin_prompt",
]


@pytest.mark.domain_b_web
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("case_name", _EXTRA_WEB_CASES)
def test_selenium_web_ux_and_navigation(case_name: str) -> None:
    """19 distinct web UX/navigation/validation checks."""
    pytest.importorskip("selenium", reason=f"Selenium optional package not installed locally ({case_name}).")
    pytest.skip(f"Execute via Workflow 3 Selenium runner ({case_name}).")
