"""Shared session-scoped Appium UiAutomator2 fixture for Domain A mobile tests."""

from __future__ import annotations

import os
from typing import Iterator

import pytest

from qa_automation.pages.android_app_page import (
    ShilpHubAndroidPage,
    appium_server_reachable,
)


@pytest.fixture(scope="session")
def android_page() -> Iterator[ShilpHubAndroidPage]:
    """Connect once to the running Appium UiAutomator2 server & ShilpHub staging APK.

    Skips cleanly when Appium-Python-Client is not installed or SHILPHUB_APPIUM_URL
    is not configured/reachable (e.g., on local dev machines without an emulator).
    """
    pytest.importorskip("appium", reason="Appium-Python-Client not installed locally.")
    url = (os.getenv("SHILPHUB_APPIUM_URL") or "").strip()
    if not appium_server_reachable(url):
        pytest.skip("No reachable Appium session configured (set SHILPHUB_APPIUM_URL).")
    page = ShilpHubAndroidPage.connect(url)
    try:
        yield page
    finally:
        page.close()
