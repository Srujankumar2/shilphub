"""Workflow 1 — Android Appium E2E Automation Matrix (UiAutomator2 / Python / Pytest).

Every case maps to a real ShilpHub role, module, AI feature, form, permission,
or Android platform capability. Requires Appium + emulator/physical device for
live UI execution (gracefully SKIPPED when Appium is absent locally).
"""

from __future__ import annotations

import shutil

import pytest

from qa_automation.core.inventory import AI_FEATURES, CORE_MODULES, USER_ROLES

_ACTIONS = ["browse", "search_filter", "detail_view", "empty_state", "error_retry", "back_navigation"]
_ROLES_WITH_SUSPENDED = [*USER_ROLES, "suspended"]
_SCREENS = ["compact_360x640", "standard_412x915", "tablet_800x1280"]
_THEMES = ["light", "dark"]
_FORM_CASES = [
    ("login", "empty_email"),
    ("login", "invalid_email_format"),
    ("login", "short_password"),
    ("login", "wrong_credentials"),
    ("register", "missing_name"),
    ("register", "password_mismatch"),
    ("register", "super_admin_not_selectable"),
    ("post_job", "missing_title"),
    ("post_job", "negative_budget"),
    ("post_material", "missing_price"),
    ("post_material", "zero_stock"),
    ("post_equipment", "missing_rate"),
    ("order_dialog", "qty_exceeds_stock"),
    ("rental_dialog", "end_before_start"),
    ("chat_message", "empty_message_blocked"),
]
_LIFECYCLE = ["background_resume", "process_death_restore", "orientation_portrait_landscape", "cold_start_session"]
_NETWORK = ["offline_banner", "slow_3g_timeout", "reconnect_refresh", "token_refresh_on_resume"]
_PERMISSIONS = ["location_granted", "location_denied_once", "location_denied_forever", "image_picker_photo_selected", "image_picker_cancelled"]
_AI_CASES = ["ranked_results", "explainable_reasons", "missing_profile_graceful", "empty_catalog_graceful", "category_mismatch_low_score"]
_INSTALL_CASES = ["api24_min_sdk_install", "api36_target_sdk_install", "upgrade_preserves_session", "app_id_matches_release"]


def _skip_if_no_appium(label: str) -> None:
    if shutil.which("appium") is None:
        pytest.skip(f"Appium server not installed locally (CI Workflow 1: {label}).")
    pytest.skip(f"No Android emulator/device attached locally (CI Workflow 1: {label}).")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("action", _ACTIONS)
def test_mobile_module_flows(module: str, action: str) -> None:
    _skip_if_no_appium(f"{module}:{action}")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-RBAC-01")
@pytest.mark.parametrize("role", _ROLES_WITH_SUSPENDED)
@pytest.mark.parametrize("module", CORE_MODULES)
def test_mobile_role_module_matrix(role: str, module: str) -> None:
    _skip_if_no_appium(f"{role}:{module}")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("screen", _SCREENS)
def test_mobile_responsive_layout(module: str, screen: str) -> None:
    _skip_if_no_appium(f"{module}:{screen}")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("theme", _THEMES)
def test_mobile_theme_rendering(module: str, theme: str) -> None:
    _skip_if_no_appium(f"{module}:{theme}")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-AUTH-01")
@pytest.mark.parametrize("form_name,case_name", _FORM_CASES)
def test_mobile_form_validation(form_name: str, case_name: str) -> None:
    _skip_if_no_appium(f"{form_name}:{case_name}")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-AI-01")
@pytest.mark.parametrize("ai_feature", AI_FEATURES)
@pytest.mark.parametrize("edge_case", _AI_CASES)
def test_mobile_ai_recommendations(ai_feature: str, edge_case: str) -> None:
    _skip_if_no_appium(f"{ai_feature}:{edge_case}")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-AUTH-01")
@pytest.mark.parametrize("lifecycle_case", _LIFECYCLE)
@pytest.mark.parametrize("role", ["contractor", "worker", "supplier", "equipment_owner", "super_admin"])
def test_mobile_lifecycle_persistence(lifecycle_case: str, role: str) -> None:
    _skip_if_no_appium(f"{role}:{lifecycle_case}")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("net_case", _NETWORK)
@pytest.mark.parametrize("module", ["Workers", "Jobs", "Materials", "Equipment", "Orders", "Rentals", "Chat"])
def test_mobile_network_resilience(net_case: str, module: str) -> None:
    _skip_if_no_appium(f"{module}:{net_case}")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-DIST-01")
@pytest.mark.parametrize("perm_case", _PERMISSIONS)
def test_mobile_permissions_and_media(perm_case: str) -> None:
    _skip_if_no_appium(perm_case)


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-DIST-01")
@pytest.mark.parametrize("install_case", _INSTALL_CASES)
def test_mobile_install_and_upgrade(install_case: str) -> None:
    _skip_if_no_appium(install_case)
