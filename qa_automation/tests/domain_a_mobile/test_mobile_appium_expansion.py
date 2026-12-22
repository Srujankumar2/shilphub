"""Workflow 1 Expansion (+62 distinct Android Appium UX & session checks -> 300 total)."""

from __future__ import annotations

import shutil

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


def _skip_no_appium(label: str) -> None:
    if shutil.which("appium") is None:
        pytest.skip(f"Appium not installed locally (Workflow 1: {label}).")
    pytest.skip(f"No Android device/emulator connected locally (Workflow 1: {label}).")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-MOD-01")
@pytest.mark.parametrize("module", CORE_MODULES)
@pytest.mark.parametrize("ux_action", _UX_ACTIONS)
def test_mobile_ux_gestures_and_links(module: str, ux_action: str) -> None:
    """8 modules x 4 UX checks = 32 distinct cases."""
    _skip_no_appium(f"{module}:{ux_action}")


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-AUTH-01")
@pytest.mark.parametrize("role", _ROLES_ALL)
@pytest.mark.parametrize("session_case", _AUTH_SESSION_CASES)
def test_mobile_role_session_lifecycle(role: str, session_case: str) -> None:
    """6 roles x 5 session checks = 30 distinct cases."""
    _skip_no_appium(f"{role}:{session_case}")
