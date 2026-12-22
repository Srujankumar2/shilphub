"""Page Object Model package for ShilpHub Web (Playwright/Selenium) and Mobile (Appium)."""

from __future__ import annotations


class ShilpHubBasePage:
    """Shared semantic locator conventions for Flutter Web & Android."""

    BRAND_TITLE = "ShilpHub"
    TAGLINE = "Connecting Construction. Building Together."
    CORE_MODULES = (
        "Workers",
        "Jobs",
        "Materials",
        "Suppliers",
        "Equipment",
        "Rentals",
        "Orders",
        "Chat",
    )

    def __init__(self, driver_or_page: object) -> None:
        self.driver = driver_or_page


class AndroidLoginPage(ShilpHubBasePage):
    """Appium UiAutomator2 semantic locator definitions for LoginScreen."""

    EMAIL_ACCESSIBILITY_ID = "email_input"
    PASSWORD_ACCESSIBILITY_ID = "password_input"
    SIGN_IN_BUTTON_TEXT = "Sign In"
    REGISTER_LINK_TEXT = "Create account"


class WebDownloadPage(ShilpHubBasePage):
    """Playwright/Selenium locator definitions for /download."""

    PATH = "/download"
    DOWNLOAD_BTN_SELECTOR = "#download-btn"
    QR_IMAGE_SELECTOR = ".qr-panel img"
    BACK_BTN_SELECTOR = ".back-btn"
    VARIANT_LINK_SELECTOR = ".variant-link"
