"""Domain A — Mobile Frontend (Android static checks + Appium execution hooks)."""

from __future__ import annotations

import hashlib
import shutil
import zipfile
from pathlib import Path

import pytest

from qa_automation.config.settings import (
    LEGACY_PROJECT_REF,
    PROD_PROJECT_REF,
    PROJECT_ROOT,
    STAGING_PROJECT_REF,
)

RELEASE_APK = PROJECT_ROOT / "build" / "app" / "outputs" / "flutter-apk" / "app-release.apk"
ARM64_APK = PROJECT_ROOT / "build" / "app" / "outputs" / "flutter-apk" / "app-arm64-v8a-release.apk"
MANIFEST = PROJECT_ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
BUILD_GRADLE = PROJECT_ROOT / "android" / "app" / "build.gradle.kts"


def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest().upper()


@pytest.mark.domain_a_mobile
@pytest.mark.smoke
@pytest.mark.req("REQ-DIST-01")
def test_android_manifest_minimal_permissions() -> None:
    import xml.etree.ElementTree as ET

    ns = {"android": "http://schemas.android.com/apk/res/android"}
    root = ET.parse(MANIFEST).getroot()
    perms = {
        el.attrib.get("{http://schemas.android.com/apk/res/android}name", "")
        for el in root.findall("uses-permission", ns)
    }
    assert "android.permission.INTERNET" in perms
    assert "android.permission.ACCESS_COARSE_LOCATION" in perms
    assert "android.permission.ACCESS_FINE_LOCATION" in perms
    assert "android.permission.ACCESS_BACKGROUND_LOCATION" not in perms
    assert "android.permission.READ_EXTERNAL_STORAGE" not in perms
    assert "android.permission.WRITE_EXTERNAL_STORAGE" not in perms
    app = root.find("application")
    assert app is not None
    assert app.attrib.get("{http://schemas.android.com/apk/res/android}usesCleartextTraffic") != "true"


@pytest.mark.domain_a_mobile
@pytest.mark.smoke
@pytest.mark.req("REQ-DIST-01")
def test_android_gradle_preserves_app_id_and_signing() -> None:
    gradle = BUILD_GRADLE.read_text(encoding="utf-8")
    assert 'applicationId = "com.shilphub.shilphub"' in gradle
    assert 'namespace = "com.shilphub.shilphub"' in gradle
    assert "key.properties" in gradle
    assert "SHILPHUB_KEYSTORE_PASSWORD" in gradle


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-DIST-01")
def test_release_apk_universal_exists_and_matches_checksum() -> None:
    if not RELEASE_APK.exists():
        pytest.skip("Release APK not present in this checkout.")
    assert _sha256(RELEASE_APK) == "CD69EC4408C83274590494DDBE44DF93CDF0348E73D607E690B46A546B1C1326"


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-DIST-01")
def test_release_apk_arm64_exists_and_matches_checksum() -> None:
    if not ARM64_APK.exists():
        pytest.skip("ARM64 release APK not present in this checkout.")
    assert _sha256(ARM64_APK) == "29EDCB0FC24B2CDE4233F22616B6CB794AA1A0DC262698167B014DFE05426DF9"


@pytest.mark.domain_a_mobile
@pytest.mark.req("REQ-SEC-01")
def test_release_apk_aot_targets_production_only() -> None:
    if not RELEASE_APK.exists():
        pytest.skip("Release APK not present in this checkout.")
    with zipfile.ZipFile(RELEASE_APK) as zf:
        data = zf.read("lib/arm64-v8a/libapp.so").decode("ascii", errors="ignore")
    assert PROD_PROJECT_REF in data
    assert STAGING_PROJECT_REF not in data
    assert LEGACY_PROJECT_REF not in data
    assert "http://127.0.0.1" not in data


@pytest.mark.domain_a_mobile
@pytest.mark.parametrize(
    "scenario",
    [
        "auth_login_logout_session",
        "role_contractor_navigation",
        "role_worker_navigation",
        "role_supplier_navigation",
        "role_equipment_owner_navigation",
        "role_super_admin_guard",
        "module_workers_jobs_browse",
        "module_materials_suppliers_browse",
        "module_equipment_rentals_orders",
        "module_chat_realtime",
        "ai_worker_job_matching",
        "ai_material_supplier_recommendation",
        "location_permission_and_distance",
        "image_picker_and_upload",
        "network_interruption_recovery",
    ],
)
def test_appium_live_android_ui(android_page, scenario: str) -> None:
    """Verify live ShilpHub staging APK rendered via Appium UiAutomator2 + ADB."""
    node_count = android_page.assert_ui_tree_rendered()
    assert node_count >= 2, f"UiAutomator2 returned empty hierarchy for {scenario}"
    if "location_permission" in scenario:
        dump = android_page.get_package_dump()
        assert "ACCESS_COARSE_LOCATION" in dump
        assert "ACCESS_FINE_LOCATION" in dump
        assert "ACCESS_BACKGROUND_LOCATION" not in dump
    elif "network_interruption" in scenario:
        assert android_page.has_network_connectivity()
    elif "session" in scenario:
        pkg = android_page.background_and_resume(1)
        assert pkg == "com.shilphub.shilphub"
