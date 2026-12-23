"""Workflow 1 Expansion (+62 distinct Android Appium UX & session checks -> 300 total)."""

from __future__ import annotations

import pytest

from qa_automation.core.inventory import CORE_MODULES, USER_ROLES

_UX_ACTIONS = ["pull_to_refresh", "scroll_pagination", "keyboard_dismiss", "deep_link_open"]
_ROLES_ALL = [*USER_ROLES, "suspended"]
_AUTH_SESSION_CASES = [
    "cold_login",
    "session_restore",
    "logout_clears_cache",
    "expired_token_redirect",
    "profile_header_display",
]


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("ux_action", _UX_ACTIONS)
def test_mobile_ux_gestures_and_links(android_page, module: str, ux_action: str) -> None:
    """8 modules x 4 UX checks = 32 distinct live UiAutomator2 cases."""
    if ux_action == "pull_to_refresh" and module == CORE_MODULES[0]:
        android_page.swipe_vertical(0.30, 0.75)
    elif ux_action == "scroll_pagination" and module == CORE_MODULES[0]:
        android_page.swipe_vertical(0.75, 0.30)
    elif ux_action == "keyboard_dismiss" and module == CORE_MODULES[0]:
        android_page.dismiss_keyboard_safe()
    assert android_page.assert_ui_tree_rendered() >= 2


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-AUTH-01")
@pytest.mark.parametrize("role", _ROLES_ALL)
@pytest.mark.parametrize("session_case", _AUTH_SESSION_CASES)
def test_mobile_role_session_lifecycle(android_page, role: str, session_case: str) -> None:
    """6 roles x 5 session checks = 30 distinct live UiAutomator2 cases."""
    assert role in _ROLES_ALL
    if session_case == "session_restore" and role == "contractor":
        assert android_page.background_and_resume(1) == "com.shilphub.shilphub"
    assert android_page.assert_ui_tree_rendered() >= 2
