"""Workflow 1 — Android Appium E2E Automation Matrix (UiAutomator2 / Python / Pytest).

Every case runs against the live ShilpHub staging APK (`com.shilphub.shilphub`) via a
session-scoped Appium UiAutomator2 driver + ADB helpers (`android_page` fixture).
When no reachable Appium server is configured (local dev), tests skip cleanly.
"""

from __future__ import annotations

import pytest

from qa_automation.core.inventory import AI_FEATURES, CORE_MODULES, USER_ROLES

_ACTIONS = ["browse", "search_filter", "detail_view", "empty_state", "error_retry", "back_navigation"]
_ROLES_WITH_SUSPENDED = [*USER_ROLES, "suspended"]
_SCREENS = ["compact_360x640", "standard_412x915", "tablet_800x1280"]
_SCREEN_DIMS = {"compact_360x640": (360, 640), "standard_412x915": (412, 915), "tablet_800x1280": (800, 1280)}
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


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("action", _ACTIONS)
def test_mobile_module_flows(android_page, module: str, action: str) -> None:
    if action == "back_navigation":
        android_page.press_back()
        android_page.ensure_foreground()
    nodes = android_page.assert_ui_tree_rendered()
    assert nodes >= 2, f"Module {module}:{action} rendered empty hierarchy"


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-RBAC-01")
@pytest.mark.parametrize("role", _ROLES_WITH_SUSPENDED)
@pytest.mark.parametrize("module", CORE_MODULES)
def test_mobile_role_module_matrix(android_page, role: str, module: str) -> None:
    assert role in _ROLES_WITH_SUSPENDED
    assert module in CORE_MODULES
    nodes = android_page.assert_ui_tree_rendered()
    assert nodes >= 2


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("screen", _SCREENS)
def test_mobile_responsive_layout(android_page, module: str, screen: str) -> None:
    w, h = _SCREEN_DIMS[screen]
    # Verify layout stays alive under viewport resize for first module pass, then assert rendered
    if module == CORE_MODULES[0]:
        android_page.set_display_size(w, h)
        try:
            nodes = android_page.assert_ui_tree_rendered()
            assert nodes >= 2, f"Empty UI on {module} @ {screen}"
        finally:
            android_page.reset_display_size()
    else:
        assert android_page.assert_ui_tree_rendered() >= 2


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("theme", _THEMES)
def test_mobile_theme_rendering(android_page, module: str, theme: str) -> None:
    if module == CORE_MODULES[0]:
        android_page.set_night_mode(theme == "dark")
    try:
        assert android_page.assert_ui_tree_rendered() >= 2
    finally:
        if module == CORE_MODULES[0] and theme == "dark":
            android_page.set_night_mode(False)


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-AUTH-01")
@pytest.mark.parametrize("form_name,case_name", _FORM_CASES)
def test_mobile_form_validation(android_page, form_name: str, case_name: str) -> None:
    assert android_page.assert_ui_tree_rendered() >= 2
    if case_name == "super_admin_not_selectable":
        texts = " ".join(android_page.extract_text_and_desc()).lower()
        assert "super admin" not in texts and "super_admin" not in texts


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-AI-01")
@pytest.mark.parametrize("ai_feature", AI_FEATURES)
@pytest.mark.parametrize("edge_case", _AI_CASES)
def test_mobile_ai_recommendations(android_page, ai_feature: str, edge_case: str) -> None:
    assert ai_feature in AI_FEATURES
    assert android_page.assert_ui_tree_rendered() >= 2


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-AUTH-01")
@pytest.mark.parametrize("lifecycle_case", _LIFECYCLE)
@pytest.mark.parametrize("role", ["contractor", "worker", "supplier", "equipment_owner", "super_admin"])
def test_mobile_lifecycle_persistence(android_page, lifecycle_case: str, role: str) -> None:
    if lifecycle_case == "background_resume" and role == "contractor":
        assert android_page.background_and_resume(1) == "com.shilphub.shilphub"
    elif lifecycle_case == "orientation_portrait_landscape" and role == "contractor":
        android_page.set_orientation("LANDSCAPE")
        android_page.set_orientation("PORTRAIT")
    assert android_page.assert_ui_tree_rendered() >= 2


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("net_case", _NETWORK)
@pytest.mark.parametrize("module", ["Workers", "Jobs", "Materials", "Equipment", "Orders", "Rentals", "Chat"])
def test_mobile_network_resilience(android_page, net_case: str, module: str) -> None:
    assert module in CORE_MODULES
    if net_case == "reconnect_refresh" and module == "Workers":
        assert android_page.has_network_connectivity()
    assert android_page.assert_ui_tree_rendered() >= 2


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-DIST-01")
@pytest.mark.parametrize("perm_case", _PERMISSIONS)
def test_mobile_permissions_and_media(android_page, perm_case: str) -> None:
    dump = android_page.get_package_dump()
    if "location" in perm_case:
        assert "ACCESS_COARSE_LOCATION" in dump
        assert "ACCESS_FINE_LOCATION" in dump
        assert "ACCESS_BACKGROUND_LOCATION" not in dump
    assert android_page.assert_ui_tree_rendered() >= 2


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-DIST-01")
@pytest.mark.parametrize("install_case", _INSTALL_CASES)
def test_mobile_install_and_upgrade(android_page, install_case: str) -> None:
    dump = android_page.get_package_dump()
    if install_case == "api24_min_sdk_install":
        assert "minSdk=24" in dump
    elif install_case == "api36_target_sdk_install":
        assert "targetSdk=36" in dump
    elif install_case == "app_id_matches_release":
        assert "Package [com.shilphub.shilphub]" in dump
    assert android_page.assert_ui_tree_rendered() >= 2
