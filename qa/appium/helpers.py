"""Helper Appium + UiAutomator2 yang ramah untuk widget Flutter UMKM Sight."""

from __future__ import annotations

import os
import shutil
import subprocess
import time
from pathlib import Path
from typing import Iterable

from appium.webdriver.common.appiumby import AppiumBy
from appium.webdriver.webdriver import WebDriver
from selenium.common.exceptions import (
    StaleElementReferenceException,
    TimeoutException,
    WebDriverException,
)
from selenium.webdriver.support.ui import WebDriverWait

from config import Settings


def xpath_literal(value: str) -> str:
    """Amankan string agar valid di dalam ekspresi XPath."""
    if "'" not in value:
        return f"'{value}'"
    if '"' not in value:
        return f'"{value}"'
    parts = value.split("'")
    joined = ", \"'\", ".join(f"'{part}'" for part in parts)
    return f"concat({joined})"


def text_xpath(needle: str, *, exact: bool = False) -> str:
    """Cocokkan teks Flutter baik di @content-desc, @text, maupun @hint."""
    lit = xpath_literal(needle)
    if exact:
        return (
            f"//*[@content-desc={lit} or @text={lit} "
            f"or normalize-space(@content-desc)={lit} or normalize-space(@text)={lit}]"
        )
    return (
        f"//*[contains(@content-desc, {lit}) "
        f"or contains(@text, {lit}) "
        f"or contains(@hint, {lit})]"
    )


def find_adb_binary() -> str:
    """Cari binary adb dari PATH, ANDROID_HOME, atau D:\\Android."""
    candidates = [
        shutil.which("adb"),
        str(Path(os.getenv("ANDROID_HOME", "")) / "platform-tools" / "adb.exe"),
        str(Path(os.getenv("ANDROID_SDK_ROOT", "")) / "platform-tools" / "adb.exe"),
        r"D:\Android\platform-tools\adb.exe",
        str(Path.home() / "AppData" / "Local" / "Android" / "Sdk" / "platform-tools" / "adb.exe"),
    ]
    for candidate in candidates:
        if candidate and Path(candidate).exists():
            return candidate
    return "adb"


class AppBot:
    """Pembungkus aksi UI & ADB agar skrip test per skenario ringkas dan stabil."""

    def __init__(self, driver: WebDriver, settings: Settings) -> None:
        self.driver = driver
        self.settings = settings
        self.adb_bin = find_adb_binary()

    # -------------------- ADB & Siklus Aplikasi --------------------

    def run_adb(self, *args: str, check: bool = False) -> subprocess.CompletedProcess[str]:
        cmd = [self.adb_bin]
        if self.settings.udid:
            cmd.extend(["-s", self.settings.udid])
        cmd.extend(args)
        return subprocess.run(cmd, capture_output=True, text=True, check=check)

    def restart_app(self, wait_seconds: float = 2.0) -> None:
        self.driver.terminate_app(self.settings.app_package)
        time.sleep(0.8)
        self.driver.activate_app(self.settings.app_package)
        time.sleep(wait_seconds)
        self.dismiss_system_dialogs()

    def set_offline(self, enabled: bool) -> None:
        """Aktifkan/matikan mode pesawat (fallback wifi+data) via ADB."""
        state = "enable" if enabled else "disable"
        res = self.run_adb("shell", "cmd", "connectivity", "airplane-mode", state)
        if res.returncode != 0:
            svc = "disable" if enabled else "enable"
            self.run_adb("shell", "svc", "wifi", svc)
            self.run_adb("shell", "svc", "data", svc)
        time.sleep(1.5)

    # -------------------- Pencarian & Interaksi Elemen --------------------

    def find_text(self, needle: str, *, timeout: float = 8.0, exact: bool = False):
        locator = (AppiumBy.XPATH, text_xpath(needle, exact=exact))
        return WebDriverWait(self.driver, timeout).until(
            lambda d: d.find_element(*locator)
        )

    def find_any_text(self, needles: Iterable[str], *, timeout: float = 12.0, exact: bool = False):
        needles_list = list(needles)
        clauses = []
        for needle in needles_list:
            lit = xpath_literal(needle)
            if exact:
                clauses.append(
                    f"@content-desc={lit} or @text={lit} "
                    f"or normalize-space(@content-desc)={lit} or normalize-space(@text)={lit}"
                )
            else:
                clauses.append(
                    f"contains(@content-desc, {lit}) or contains(@text, {lit}) or contains(@hint, {lit})"
                )
        combined_xpath = f"//*[{' or '.join(clauses)}]"
        end_at = time.time() + timeout
        while time.time() < end_at:
            try:
                found = self.driver.find_elements(AppiumBy.XPATH, combined_xpath)
                if found:
                    el = found[0]
                    blob = " ".join(
                        filter(
                            None,
                            [
                                el.get_attribute("content-desc"),
                                el.get_attribute("text"),
                                el.get_attribute("hint"),
                            ],
                        )
                    )
                    for needle in needles_list:
                        if (needle == blob.strip()) if exact else (needle in blob):
                            return needle, el
                    return needles_list[0], el
            except WebDriverException:
                pass
            time.sleep(0.3)
        raise TimeoutException(f"Tidak menemukan satu pun teks: {needles_list}")

    def try_find_text(self, needle: str, *, exact: bool = False):
        try:
            elements = self.driver.find_elements(
                AppiumBy.XPATH, text_xpath(needle, exact=exact)
            )
            return elements[0] if elements else None
        except WebDriverException:
            return None

    def is_visible(self, needle: str, *, timeout: float = 0.0, exact: bool = False) -> bool:
        if timeout <= 0:
            return self.try_find_text(needle, exact=exact) is not None
        try:
            self.find_text(needle, timeout=timeout, exact=exact)
            return True
        except TimeoutException:
            return False

    def tap_text(self, needle: str, *, timeout: float = 10.0, exact: bool = False) -> None:
        el = self.find_text(needle, timeout=timeout, exact=exact)
        el.click()

    def tap_if_visible(self, needle: str, *, exact: bool = False) -> bool:
        el = self.try_find_text(needle, exact=exact)
        if el is None:
            return False
        el.click()
        return True

    def tap_at_ratio(self, x_ratio: float, y_ratio: float) -> None:
        size = self.driver.get_window_size()
        x = int(size["width"] * x_ratio)
        y = int(size["height"] * y_ratio)
        self.driver.tap([(x, y)])

    def scroll_down(self, distance_ratio: float = 0.45) -> None:
        size = self.driver.get_window_size()
        start_x = int(size["width"] * 0.5)
        start_y = int(size["height"] * 0.72)
        end_y = max(80, int(start_y - size["height"] * distance_ratio))
        self.driver.swipe(start_x, start_y, start_x, end_y, duration=450)

    def scroll_up(self, distance_ratio: float = 0.45) -> None:
        size = self.driver.get_window_size()
        start_x = int(size["width"] * 0.5)
        start_y = int(size["height"] * 0.30)
        end_y = min(size["height"] - 80, int(start_y + size["height"] * distance_ratio))
        self.driver.swipe(start_x, start_y, start_x, end_y, duration=450)

    def pull_to_refresh(self) -> None:
        size = self.driver.get_window_size()
        x = int(size["width"] * 0.5)
        self.driver.swipe(x, int(size["height"] * 0.32), x, int(size["height"] * 0.78), duration=500)

    def safe_hide_keyboard(self) -> None:
        try:
            if self.driver.is_keyboard_shown():
                self.driver.hide_keyboard()
                time.sleep(0.35)
        except WebDriverException:
            pass

    def ensure_foreground(self) -> None:
        """Pastikan aplikasi UMKM Sight berada di foreground (bukan Home screen)."""
        try:
            current = self.driver.current_package
        except WebDriverException:
            current = ""
        if current != self.settings.app_package:
            self.driver.activate_app(self.settings.app_package)
            time.sleep(1.5)

    def edit_fields(self, *, timeout: float = 8.0):
        return WebDriverWait(self.driver, timeout).until(
            lambda d: d.find_elements(AppiumBy.CLASS_NAME, "android.widget.EditText")
        )

    def fill_edit_by_index(
        self, index: int, value: str, *, clear: bool = True, hide_kb: bool = True
    ) -> None:
        fields = self.edit_fields()
        if index >= len(fields):
            self.safe_hide_keyboard()
            self.scroll_down(0.35)
            time.sleep(0.4)
            fields = self.edit_fields()
        if index >= len(fields):
            raise IndexError(
                f"EditText index {index} tidak ditemukan (total field: {len(fields)})"
            )
        el = fields[index]
        el.click()
        if clear:
            try:
                el.clear()
            except (StaleElementReferenceException, WebDriverException):
                fields = self.edit_fields()
                el = fields[index]
                el.clear()
        if value:
            el.send_keys(value)
        if hide_kb:
            self.safe_hide_keyboard()

    def fill_edit_by_hint(
        self, hint: str, value: str, *, hide_kb: bool = True, scroll_if_missing: bool = True
    ) -> None:
        if not self.is_visible(hint, timeout=3.0) and scroll_if_missing:
            self.safe_hide_keyboard()
            self.scroll_down(0.35)
            time.sleep(0.4)
        el = self.find_text(hint, timeout=8.0)
        el.click()
        try:
            el.clear()
        except WebDriverException:
            pass
        if value:
            el.send_keys(value)
        if hide_kb:
            self.safe_hide_keyboard()

    def page_text_snapshot(self) -> str:
        """Ambil seluruh teks & content-desc yang tampil di layar."""
        return self.driver.page_source

    # -------------------- Dialog & Navigasi Umum --------------------

    def dismiss_system_dialogs(self) -> None:
        """Tutup dialog izin notifikasi Android bila muncul."""
        for label in ("Allow", "Izinkan", "Saat aplikasi digunakan", "While using the app"):
            if self.tap_if_visible(label, exact=True):
                time.sleep(0.5)
                break

    def wait_gone(self, needle: str, *, timeout: float = 5.0, exact: bool = False) -> None:
        """Tunggu sampai elemen teks benar-benar hilang dari layar."""
        end_at = time.time() + timeout
        while time.time() < end_at:
            if self.try_find_text(needle, exact=exact) is None:
                return
            time.sleep(0.25)

    def close_modals(self) -> None:
        """Tutup dialog atau bottom sheet yang masih terbuka (mis. sisa tes sebelumnya)."""
        modal_markers = (
            "Pilih Produk",
            "Kelola Kategori",
            "Simpan Produk",
            "Simpan Perubahan",
            "Koreksi Stok",
            "Catat Stok Masuk",
            "Simpan & Catat Penjualan",
            "Audit Stok Gudang",
            "Arsipkan produk?",
            "Keluar dari akun?",
            "Ubah Informasi Toko",
            "Ubah Profil",
            "Ubah Email",
        )
        for _ in range(5):
            if not any(self.is_visible(m) for m in modal_markers):
                return
            self.safe_hide_keyboard()
            if self.tap_if_visible("Tutup", exact=True):
                time.sleep(0.5)
                continue
            if self.tap_if_visible("Batal", exact=True):
                time.sleep(0.5)
                continue
            # Untuk bottom sheet tanpa tombol Tutup/Batal (mis. Kelola Kategori / Pilih Produk / Ubah)
            try:
                self.driver.back()
            except WebDriverException:
                pass
            time.sleep(0.6)

    def wait_app_ready(self, timeout: float = 20.0) -> str:
        needles = [
            "Lewati",
            "Masuk ke akun Anda",
            "Selamat datang di UMKM Sight",
            "Lupa kata sandi?",
            "Catat Penjualan",
            "Beranda",
            "Kelola persediaan tokomu",
            "Riwayat keluar masuk persediaan barang",
            "Profil & Pengaturan",
            "Pilih Produk",
            "Kelola Kategori",
            "Simpan Produk",
            "Simpan Perubahan",
            "Koreksi Stok",
            "Arsipkan produk?",
            "Keluar dari akun?",
            "Ubah Informasi Toko",
            "Ubah Profil",
        ]
        self.ensure_foreground()
        self.dismiss_system_dialogs()
        try:
            matched, _ = self.find_any_text(needles, timeout=min(timeout, 12.0))
            return matched
        except TimeoutException:
            # Self-recovery jika ada dialog/layar tak terduga tertinggal dari tes sebelumnya
            self.restart_app(wait_seconds=2.5)
            matched, _ = self.find_any_text(needles, timeout=timeout)
            return matched

    def ensure_on_login(self, timeout: float = 20.0) -> None:
        """Pastikan layar berada di LoginPage (`Masuk ke akun Anda`)."""
        state = self.wait_app_ready(timeout=timeout)
        if state in (
            "Pilih Produk",
            "Kelola Kategori",
            "Simpan Produk",
            "Simpan Perubahan",
            "Koreksi Stok",
            "Arsipkan produk?",
            "Keluar dari akun?",
            "Ubah Informasi Toko",
            "Ubah Profil",
        ):
            self.close_modals()
            state = self.wait_app_ready(timeout=timeout)

        if state == "Lewati":
            self.tap_text("Lewati", exact=True)
            self.find_text("Masuk ke akun Anda", timeout=10.0)
            return

        if state == "Masuk ke akun Anda":
            return

        if state in ("Selamat datang di UMKM Sight", "Lupa kata sandi?"):
            if not self.tap_if_visible("Kembali", exact=True):
                if not self.tap_if_visible("Masuk", exact=True):
                    self.scroll_down(0.4)
                    self.tap_if_visible("Masuk", exact=True)
            self.find_text("Masuk ke akun Anda", timeout=10.0)
            return

        # Sedang login (Beranda/Shell) -> logout lewat Profil
        self.logout_via_ui()
        self.find_text("Masuk ke akun Anda", timeout=15.0)

    def ensure_logged_in(self, email: str, password: str) -> None:
        """Pastikan sesi sudah masuk ke shell utama dengan akun yang ditentukan."""
        state = self.wait_app_ready()
        if state in (
            "Pilih Produk",
            "Kelola Kategori",
            "Simpan Produk",
            "Simpan Perubahan",
            "Koreksi Stok",
            "Arsipkan produk?",
            "Keluar dari akun?",
            "Ubah Informasi Toko",
            "Ubah Profil",
        ):
            self.close_modals()
            state = self.wait_app_ready()

        if state in (
            "Catat Penjualan",
            "Beranda",
            "Kelola persediaan tokomu",
            "Riwayat keluar masuk persediaan barang",
            "Profil & Pengaturan",
        ):
            if state == "Profil & Pengaturan":
                self.tap_if_visible("Kembali", exact=True)
            return

        self.ensure_on_login()
        self.login_with(email, password)
        self.find_any_text(["Catat Penjualan", "Beranda"], timeout=20.0)

    def login_with(self, email: str, password: str) -> None:
        self.ensure_on_login()
        self.fill_edit_by_index(0, email)
        self.fill_edit_by_index(1, password)
        # Di LoginPage tombol utama berlabel 'Masuk' (judul app bar juga 'Masuk', ambil yang terakhir/filled)
        masuk_buttons = self.driver.find_elements(
            AppiumBy.XPATH, text_xpath("Masuk", exact=True)
        )
        if not masuk_buttons:
            raise TimeoutException("Tombol Masuk tidak ditemukan")
        masuk_buttons[-1].click()

    def go_tab(self, tab_label: str) -> None:
        """Pindah tab BottomNav: 'Beranda', 'Produk', 'Transaksi', atau 'Analitik'."""
        self.close_modals()
        if self.is_visible("Profil & Pengaturan"):
            if not self.tap_if_visible("Kembali", exact=True):
                self.driver.back()
            time.sleep(0.5)

        if tab_label == "Produk" and self.is_visible("Kelola persediaan tokomu"):
            return
        if tab_label == "Transaksi" and self.is_visible("Riwayat keluar masuk persediaan barang"):
            return

        # Ambil match terakhir dengan exact=False (Material NavigationBar sering menambah suffix 'Tab X of Y')
        WebDriverWait(self.driver, 10.0).until(
            lambda d: len(d.find_elements(AppiumBy.XPATH, text_xpath(tab_label, exact=False))) > 0
        )
        matches = self.driver.find_elements(
            AppiumBy.XPATH, text_xpath(tab_label, exact=False)
        )
        matches[-1].click()
        time.sleep(0.8)

    def open_profile(self) -> None:
        """Buka halaman Profil dari avatar kanan atas di AppTopBar."""
        if self.is_visible("Profil & Pengaturan"):
            return
        notif_btn = self.find_text("Notifikasi", timeout=10.0)
        rect = notif_btn.rect
        avatar_x = int(rect["x"] + rect["width"] + max(24, rect["width"] * 0.62))
        avatar_y = int(rect["y"] + rect["height"] / 2)
        self.driver.tap([(avatar_x, avatar_y)])
        self.find_text("Profil & Pengaturan", timeout=10.0)

    def logout_via_ui(self) -> None:
        """Logout dari menu Profil & Pengaturan (`TC-078`)."""
        self.open_profile()
        for _ in range(5):
            if self.is_visible("Keluar Akun"):
                break
            self.scroll_down(0.55)
            time.sleep(0.4)
        self.tap_text("Keluar Akun", timeout=8.0)
        self.find_text("Keluar dari akun?", timeout=8.0)
        self.tap_text("Keluar", exact=True, timeout=8.0)
        self.find_any_text(["Masuk ke akun Anda", "Lewati"], timeout=15.0)
        if self.is_visible("Lewati"):
            self.tap_text("Lewati", exact=True)
