"""Reusable Appium UiAutomator2 Page Object for ShilpHub Android (com.shilphub.shilphub)."""

from __future__ import annotations

import os
import subprocess
import time
import xml.etree.ElementTree as ET
from typing import Any

import httpx

APP_PACKAGE = "com.shilphub.shilphub"
APP_ACTIVITY = ".MainActivity"
DEFAULT_APPIUM_URL = "http://127.0.0.1:4723"


def appium_server_reachable(url: str | None = None) -> bool:
    base = (url or os.getenv("SHILPHUB_APPIUM_URL") or "").strip().rstrip("/")
    if not base:
        return False
    try:
        with httpx.Client(timeout=3.0) as client:
            resp = client.get(f"{base}/status")
            return resp.status_code == 200
    except Exception:
        return False


def _run_adb(*args: str, timeout: int = 15) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["adb", *args],
        capture_output=True,
        text=True,
        timeout=timeout,
        check=False,
    )


class ShilpHubAndroidPage:
    """Session-scoped UiAutomator2 + ADB driver wrapper for ShilpHub."""

    def __init__(self, driver: Any) -> None:
        self.driver = driver
        self._window_size: dict[str, int] | None = None

    @classmethod
    def connect(cls, appium_url: str | None = None) -> "ShilpHubAndroidPage":
        from appium import webdriver
        from appium.options.android import UiAutomator2Options

        url = (appium_url or os.getenv("SHILPHUB_APPIUM_URL") or DEFAULT_APPIUM_URL).rstrip("/")
        opts = UiAutomator2Options()
        opts.platform_name = "Android"
        opts.automation_name = "UiAutomator2"
        opts.app_package = APP_PACKAGE
        opts.app_activity = APP_ACTIVITY
        opts.no_reset = True
        opts.new_command_timeout = 300
        opts.auto_grant_permissions = True
        driver = webdriver.Remote(command_executor=url, options=opts)
        page = cls(driver)
        # Allow Flutter engine first frame to render
        time.sleep(3.0)
        page.ensure_foreground()
        return page

    @property
    def window_size(self) -> dict[str, int]:
        if self._window_size is None:
            self._window_size = self.driver.get_window_size()
        return self._window_size

    def ensure_foreground(self) -> str:
        pkg = self.driver.current_package
        if pkg != APP_PACKAGE:
            self.driver.activate_app(APP_PACKAGE)
            time.sleep(1.0)
            pkg = self.driver.current_package
        assert pkg == APP_PACKAGE, f"Expected foreground package {APP_PACKAGE}, got {pkg}"
        return pkg

    def get_page_xml(self) -> ET.Element:
        src = self.driver.page_source
        assert src and "<hierarchy" in src, "Empty or invalid UiAutomator2 page_source XML"
        return ET.fromstring(src)

    def assert_ui_tree_rendered(self) -> int:
        self.ensure_foreground()
        root = self.get_page_xml()
        nodes = list(root.iter())
        assert len(nodes) >= 2, f"Expected rendered view hierarchy, got {len(nodes)} nodes"
        return len(nodes)

    def extract_text_and_desc(self) -> list[str]:
        root = self.get_page_xml()
        values: list[str] = []
        for el in root.iter():
            for attr in ("content-desc", "text"):
                val = (el.attrib.get(attr) or "").strip()
                if val:
                    values.append(val)
        return values

    def press_back(self) -> None:
        self.driver.back()
        time.sleep(0.3)

    def dismiss_keyboard_safe(self) -> None:
        try:
            self.driver.hide_keyboard()
        except Exception:
            pass

    def background_and_resume(self, seconds: int = 1) -> str:
        self.driver.background_app(seconds)
        time.sleep(0.5)
        return self.ensure_foreground()

    def swipe_vertical(self, start_ratio: float, end_ratio: float, duration_ms: int = 350) -> None:
        sz = self.window_size
        cx = sz["width"] // 2
        y1 = int(sz["height"] * start_ratio)
        y2 = int(sz["height"] * end_ratio)
        self.driver.swipe(cx, y1, cx, y2, duration_ms)

    def set_display_size(self, width: int, height: int) -> None:
        res = _run_adb("shell", "wm", "size", f"{width}x{height}")
        assert res.returncode == 0, f"adb wm size failed: {res.stderr}"
        self._window_size = None

    def reset_display_size(self) -> None:
        _run_adb("shell", "wm", "size", "reset")
        self._window_size = None

    def set_night_mode(self, enabled: bool) -> None:
        mode = "yes" if enabled else "no"
        res = _run_adb("shell", "cmd", "uimode", "night", mode)
        assert res.returncode == 0, f"adb uimode failed: {res.stderr}"

    def set_orientation(self, orientation: str) -> str:
        target = orientation.upper()
        self.driver.orientation = target
        time.sleep(0.4)
        return str(self.driver.orientation).upper()

    def get_package_dump(self) -> str:
        res = _run_adb("shell", "dumpsys", "package", APP_PACKAGE)
        assert res.returncode == 0, f"dumpsys package failed: {res.stderr}"
        return res.stdout

    def has_network_connectivity(self) -> bool:
        res = _run_adb("shell", "dumpsys", "connectivity")
        return res.returncode == 0 and ("CONNECTED" in res.stdout or "VALIDATED" in res.stdout)

    def close(self) -> None:
        try:
            self.reset_display_size()
        except Exception:
            pass
        try:
            self.set_night_mode(False)
        except Exception:
            pass
        try:
            self.driver.quit()
        except Exception:
            pass
