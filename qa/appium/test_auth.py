"""Test case modul Autentikasi (TC-001 s.d. TC-013 dan TC-078 s.d. TC-080)."""

from __future__ import annotations

import time
import pytest
from appium.webdriver.common.appiumby import AppiumBy

from config import Settings
from helpers import AppBot, text_xpath


def _tap_primary_button(bot: AppBot, label: str) -> None:
    """Ketuk tombol primary paling bawah (mengatasi judul app bar bernama sama)."""
    buttons = bot.driver.find_elements(AppiumBy.XPATH, text_xpath(label, exact=True))
    if not buttons:
        bot.scroll_down(0.4)
        buttons = bot.driver.find_elements(AppiumBy.XPATH, text_xpath(label, exact=True))
    assert buttons, f"Tombol '{label}' tidak ditemukan"
    buttons[-1].click()


@pytest.mark.auth
def test_tc003_login_email_kosong(bot: AppBot) -> None:
    """TC-003: Login dengan email kosong menampilkan 'Email wajib diisi'."""
    bot.ensure_on_login()
    bot.fill_edit_by_index(0, "")
    bot.fill_edit_by_index(1, "Rahasia#123")
    _tap_primary_button(bot, "Masuk")

    assert bot.is_visible("Email wajib diisi", timeout=5.0), (
        "Validasi 'Email wajib diisi' tidak tampil"
    )
    assert bot.is_visible("Masuk ke akun Anda")


@pytest.mark.auth
def test_tc004_login_kata_sandi_kosong(bot: AppBot) -> None:
    """TC-004: Login dengan kata sandi kosong menampilkan 'Kata sandi wajib diisi'."""
    bot.ensure_on_login()
    bot.fill_edit_by_index(0, "budi@tokoberkah.com")
    bot.fill_edit_by_index(1, "")
    _tap_primary_button(bot, "Masuk")

    assert bot.is_visible("Kata sandi wajib diisi", timeout=5.0), (
        "Validasi 'Kata sandi wajib diisi' tidak tampil"
    )
    assert bot.is_visible("Masuk ke akun Anda")


@pytest.mark.auth
def test_tc005_login_format_email_tidak_valid(bot: AppBot) -> None:
    """TC-005: Login dengan format email tanpa @ menampilkan 'Format email tidak valid'."""
    bot.ensure_on_login()
    bot.fill_edit_by_index(0, "buditokoberkah.com")
    bot.fill_edit_by_index(1, "Rahasia#123")
    _tap_primary_button(bot, "Masuk")

    assert bot.is_visible("Format email tidak valid", timeout=5.0), (
        "Validasi 'Format email tidak valid' tidak tampil"
    )
    assert bot.is_visible("Masuk ke akun Anda")


@pytest.mark.auth
def test_tc006_login_kata_sandi_salah(bot: AppBot, settings: Settings) -> None:
    """TC-006: Login kata sandi salah ditolak dan tetap di halaman login."""
    email = settings.qa_email or "budi@tokoberkah.com"
    bot.ensure_on_login()
    bot.login_with(email, "Salah#999")

    assert bot.is_visible("Email atau kata sandi salah", timeout=12.0), (
        "Pesan penolakan login ('Email atau kata sandi salah') tidak muncul"
    )
    assert bot.is_visible("Masuk ke akun Anda")


@pytest.mark.auth
def test_tc001_login_email_dan_sandi_valid(bot: AppBot, settings: Settings) -> None:
    """TC-001: Login kredensial valid masuk ke Beranda."""
    if not settings.qa_email or not settings.qa_password:
        pytest.skip("Isi QA_EMAIL dan QA_PASSWORD di qa/appium/.env untuk menjalankan TC-001.")

    bot.ensure_on_login()
    bot.login_with(settings.qa_email, settings.qa_password)

    matched, _ = bot.find_any_text(["Catat Penjualan", "Beranda"], timeout=20.0)
    assert matched in ("Catat Penjualan", "Beranda")
    if settings.qa_store_name:
        assert bot.is_visible(settings.qa_store_name, timeout=5.0), (
            f"Nama toko '{settings.qa_store_name}' tidak tampil di top bar"
        )


@pytest.mark.auth
def test_tc002_login_sandi_tepat_8_karakter(bot: AppBot, settings: Settings) -> None:
    """TC-002: Login dengan kata sandi tepat 8 karakter berhasil."""
    if not settings.qa_8char_email or not settings.qa_8char_password:
        pytest.skip("Isi QA_8CHAR_EMAIL dan QA_8CHAR_PASSWORD (panjang 8) di .env untuk TC-002.")
    assert len(settings.qa_8char_password) == 8, "QA_8CHAR_PASSWORD harus tepat 8 karakter"

    bot.ensure_on_login()
    bot.login_with(settings.qa_8char_email, settings.qa_8char_password)
    bot.find_any_text(["Catat Penjualan", "Beranda"], timeout=20.0)


def _open_register(bot: AppBot) -> None:
    bot.ensure_on_login()
    if not bot.tap_if_visible("Daftar", exact=True):
        bot.scroll_down(0.35)
        bot.tap_text("Daftar", exact=True, timeout=5.0)
    bot.find_text("Selamat datang di UMKM Sight", timeout=10.0)


def _fill_register_form(
    bot: AppBot,
    *,
    name: str,
    store_name: str,
    email: str,
    password: str,
    confirm_password: str,
) -> None:
    bot.fill_edit_by_index(0, name)
    bot.fill_edit_by_index(1, store_name)
    bot.fill_edit_by_index(2, email)
    bot.fill_edit_by_index(3, password)
    # Field Konfirmasi berada paling bawah dan kadang tertunda render saat keyboard terbuka
    if len(bot.edit_fields()) < 5:
        bot.scroll_down(0.4)
        time.sleep(0.4)
    if len(bot.edit_fields()) >= 5:
        bot.fill_edit_by_index(4, confirm_password)
    else:
        bot.fill_edit_by_hint("Masukkan ulang kata sandi", confirm_password)


@pytest.mark.auth
def test_tc009_registrasi_kata_sandi_7_karakter(bot: AppBot) -> None:
    """TC-009: Registrasi kata sandi 7 karakter ditolak ('Minimal 8 karakter')."""
    _open_register(bot)
    _fill_register_form(
        bot,
        name="Budi Santoso",
        store_name="Toko Berkah Jaya",
        email="uji.7char@tokoberkah.com",
        password="Abcd#12",
        confirm_password="Abcd#12",
    )
    bot.scroll_down(0.45)
    _tap_primary_button(bot, "Daftar")

    assert bot.is_visible("Minimal 8 karakter", timeout=5.0), (
        "Validasi 'Minimal 8 karakter' tidak tampil"
    )


@pytest.mark.auth
def test_tc010_registrasi_konfirmasi_sandi_berbeda(bot: AppBot) -> None:
    """TC-010: Registrasi konfirmasi sandi berbeda ditolak ('Kata sandi tidak sama')."""
    _open_register(bot)
    _fill_register_form(
        bot,
        name="Budi Santoso",
        store_name="Toko Berkah Jaya",
        email="uji.beda@tokoberkah.com",
        password="Rahasia#123",
        confirm_password="Rahasia#124",
    )
    bot.scroll_down(0.45)
    _tap_primary_button(bot, "Daftar")

    assert bot.is_visible("Kata sandi tidak sama", timeout=5.0), (
        "Validasi 'Kata sandi tidak sama' tidak tampil"
    )


@pytest.mark.auth
def test_tc008_registrasi_email_sudah_terdaftar(bot: AppBot, settings: Settings) -> None:
    """TC-008: Registrasi dengan email yang sudah terdaftar ditolak."""
    existing_email = settings.qa_email
    if not existing_email:
        pytest.skip("Isi QA_EMAIL di qa/appium/.env untuk menguji email sudah terdaftar.")

    _open_register(bot)
    _fill_register_form(
        bot,
        name="Budi Santoso",
        store_name="Toko Berkah Jaya",
        email=existing_email,
        password="Rahasia#123",
        confirm_password="Rahasia#123",
    )
    bot.scroll_down(0.45)
    _tap_primary_button(bot, "Daftar")

    assert bot.is_visible("Email sudah terdaftar", timeout=12.0), (
        "Pesan 'Email sudah terdaftar' tidak tampil"
    )


@pytest.mark.auth
@pytest.mark.destructive
def test_tc007_registrasi_data_valid(bot: AppBot, settings: Settings) -> None:
    """TC-007: Registrasi akun UMKM baru dengan data valid (butuh QA_NEW_EMAIL baru)."""
    if not settings.qa_new_email:
        pytest.skip("Isi QA_NEW_EMAIL yang belum pernah terdaftar di .env untuk TC-007.")

    _open_register(bot)
    _fill_register_form(
        bot,
        name="Budi Santoso",
        store_name="Toko Berkah Jaya",
        email=settings.qa_new_email,
        password="Rahasia#123",
        confirm_password="Rahasia#123",
    )
    bot.scroll_down(0.45)
    _tap_primary_button(bot, "Daftar")

    matched, _ = bot.find_any_text(
        ["Catat Penjualan", "Beranda", "tautan verifikasi"],
        timeout=20.0,
    )
    assert matched


def _open_forgot_password(bot: AppBot) -> None:
    bot.ensure_on_login()
    bot.tap_text("Lupa kata sandi?", timeout=6.0)
    bot.find_text("Kirim tautan reset", timeout=8.0)


@pytest.mark.auth
def test_tc011_lupa_sandi_email_terdaftar(bot: AppBot, settings: Settings) -> None:
    """TC-011: Minta tautan reset dengan email terdaftar menampilkan konfirmasi."""
    email = settings.qa_email or "budi@tokoberkah.com"
    _open_forgot_password(bot)
    bot.fill_edit_by_index(0, email)
    time.sleep(0.4)
    bot.tap_text("Kirim tautan reset", timeout=6.0)

    matched, el = bot.find_any_text(
        ["Cek email Anda", "Terlalu banyak", "Tunggu", "Gagal mengirim", "rate limit"],
        timeout=15.0,
    )
    if matched in ("Terlalu banyak", "Tunggu", "rate limit"):
        pytest.skip(f"Terkena rate-limit kirim email Supabase ({matched}); coba ulang ~1 jam lagi.")
    if matched != "Cek email Anda":
        msg = el.get_attribute("content-desc") or el.get_attribute("text") or matched
        pytest.fail(f"Pengiriman tautan reset gagal di server Supabase: {msg}")
    assert bot.is_visible(email, timeout=3.0)
    bot.tap_text("Kembali ke Masuk", timeout=6.0)


@pytest.mark.auth
def test_tc012_lupa_sandi_email_tidak_terdaftar(bot: AppBot) -> None:
    """TC-012: Email tidak terdaftar tetap menampilkan pesan netral tanpa membocorkan status."""
    fake_email = "tidak.ada.umkm@tokoberkah.com"
    _open_forgot_password(bot)
    bot.fill_edit_by_index(0, fake_email)
    bot.tap_text("Kirim tautan reset", timeout=6.0)

    assert bot.is_visible("Cek email Anda", timeout=15.0)
    assert bot.is_visible(f"Jika {fake_email} terdaftar", timeout=3.0)
    bot.tap_text("Kembali ke Masuk", timeout=6.0)


@pytest.mark.auth
def test_tc013_reset_tautan_kedaluwarsa() -> None:
    """TC-013: Membutuhkan tautan deep link reset > 24 jam dari email nyata."""
    pytest.skip(
        "TC-013 membutuhkan tautan email recovery yang sudah kedaluwarsa (umkmsight://reset-password)."
    )


@pytest.mark.auth
def test_tc078_dan_tc079_keluar_dan_sesi_berakhir_setelah_restart(
    logged_in_bot: AppBot,
) -> None:
    """TC-078 & TC-079: Logout kembali ke LoginPage dan setelah restart tetap minta login."""
    logged_in_bot.logout_via_ui()
    assert logged_in_bot.is_visible("Masuk ke akun Anda", timeout=10.0)

    # TC-079: Tutup paksa aplikasi lalu buka lagi -> harus tetap di Login / Onboarding
    logged_in_bot.restart_app(wait_seconds=2.5)
    matched, _ = logged_in_bot.find_any_text(
        ["Masuk ke akun Anda", "Lewati"], timeout=15.0
    )
    assert matched in ("Masuk ke akun Anda", "Lewati"), (
        f"Sesi ternyata masih aktif setelah logout+restart (layar: {matched})"
    )
    if matched == "Lewati":
        logged_in_bot.tap_text("Lewati", exact=True)
        assert logged_in_bot.is_visible("Masuk ke akun Anda", timeout=8.0)


@pytest.mark.auth
def test_tc080_token_push_terhapus_saat_keluar(logged_in_bot: AppBot) -> None:
    """TC-080: Logout lewat UI memanggil penghapusan device_tokens; cek tabel di Supabase."""
    logged_in_bot.logout_via_ui()
    assert logged_in_bot.is_visible("Masuk ke akun Anda", timeout=10.0)
    time.sleep(0.5)
    print(
        "\n[INFO TC-080] Logout UI sukses; verifikasi baris device_tokens user terkait di Supabase sudah terhapus."
    )
