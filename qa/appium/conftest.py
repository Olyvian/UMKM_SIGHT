"""Pytest fixtures dan konfigurasi driver Appium untuk UMKM Sight."""

from __future__ import annotations

import os
from datetime import datetime
from typing import Iterator

import pytest
from appium import webdriver
from appium.options.android import UiAutomator2Options
from appium.webdriver.webdriver import WebDriver

from config import SCREENSHOT_DIR, Settings
from helpers import AppBot


def pytest_addoption(parser: pytest.Parser) -> None:
    parser.addoption("--udid", action="store", default="", help="UDID device dari adb devices")
    parser.addoption("--apk", action="store", default="", help="Path opsional ke APK debug")
    parser.addoption("--email", action="store", default="", help="Override QA_EMAIL")
    parser.addoption("--password", action="store", default="", help="Override QA_PASSWORD")


@pytest.fixture(scope="session")
def settings(request: pytest.FixtureRequest) -> Settings:
    for opt, env_name in (
        ("--udid", "APPIUM_UDID"),
        ("--apk", "APPIUM_APP_PATH"),
        ("--email", "QA_EMAIL"),
        ("--password", "QA_PASSWORD"),
    ):
        val = request.config.getoption(opt)
        if val:
            os.environ[env_name] = val
    return Settings.from_env()


def _build_options(cfg: Settings) -> UiAutomator2Options:
    options = UiAutomator2Options()
    options.platform_name = "Android"
    options.automation_name = "UiAutomator2"
    options.app_package = cfg.app_package
    options.app_activity = cfg.app_activity
    options.no_reset = True
    options.new_command_timeout = 180
    options.auto_grant_permissions = True
    # Penting untuk Flutter: hindari UiAutomator2 menunggu animasi idle selamanya
    options.set_capability("appium:settings[waitForIdleTimeout]", 0)
    options.set_capability("appium:disableIdLocatorAutocompletion", True)

    if cfg.udid:
        options.udid = cfg.udid
        options.device_name = cfg.udid
    else:
        options.device_name = "Android"

    if cfg.app_path:
        options.app = cfg.app_path

    return options


@pytest.fixture(scope="session")
def driver(settings: Settings) -> Iterator[WebDriver]:
    options = _build_options(settings)
    drv = webdriver.Remote(settings.appium_url, options=options)
    drv.update_settings({"waitForIdleTimeout": 0})
    yield drv
    drv.quit()


@pytest.fixture(scope="session")
def bot(driver: WebDriver, settings: Settings) -> AppBot:
    return AppBot(driver, settings)


@pytest.fixture()
def logged_in_bot(bot: AppBot, settings: Settings) -> AppBot:
    if not settings.qa_email or not settings.qa_password:
        pytest.skip("Isi QA_EMAIL dan QA_PASSWORD di qa/appium/.env untuk menjalankan tes ini.")
    bot.ensure_logged_in(settings.qa_email, settings.qa_password)
    return bot


@pytest.hookimpl(hookwrapper=True)
def pytest_runtest_makereport(item: pytest.Item, call: pytest.CallInfo):
    outcome = yield
    report = outcome.get_result()
    if report.when in ("setup", "call") and report.failed:
        drv = item.funcargs.get("driver")
        if drv is None and "bot" in item.funcargs:
            drv = item.funcargs["bot"].driver
        if drv is None and "logged_in_bot" in item.funcargs:
            drv = item.funcargs["logged_in_bot"].driver
        if drv is not None:
            SCREENSHOT_DIR.mkdir(parents=True, exist_ok=True)
            stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
            out = SCREENSHOT_DIR / f"FAIL_{item.name}_{report.when}_{stamp}.png"
            try:
                drv.save_screenshot(str(out))
                print(f"\n[SCREENSHOT FAIL] {out}")
            except Exception:
                pass
