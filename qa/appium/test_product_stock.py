"""Test case modul Produk (TC-017 s.d. TC-026) dan Stok (TC-027 s.d. TC-032)."""

from __future__ import annotations

import time
import pytest
from appium.webdriver.common.appiumby import AppiumBy

from helpers import AppBot, text_xpath


def _search_product(bot: AppBot, query: str) -> None:
    bot.go_tab("Produk")
    search_fields = bot.driver.find_elements(
        AppiumBy.CLASS_NAME, "android.widget.EditText"
    )
    assert search_fields, "Kolom pencarian produk tidak ditemukan"
    el = search_fields[0]
    el.click()
    try:
        el.clear()
    except Exception:
        pass
    if query:
        el.send_keys(query)
    bot.safe_hide_keyboard()
    time.sleep(0.8)


def _open_first_product_menu(bot: AppBot) -> None:
    if bot.try_find_text("Aksi produk") is None:
        _search_product(bot, "")
    menu_btn = bot.find_text("Aksi produk", timeout=8.0)
    menu_btn.click()
    time.sleep(0.5)


def _select_category_in_form(bot: AppBot) -> None:
    prompt = bot.try_find_text("Pilih kategori")
    if prompt is None:
        return
    rect = prompt.rect
    prompt.click()
    time.sleep(0.5)
    try:
        _, el = bot.find_any_text(
            ["Sembako", "Makanan & Minuman", "Fashion", "Kerajinan", "Kecantikan", "Lainnya"],
            timeout=4.0,
        )
        el.click()
    except Exception:
        # Fallback jika toko memakai kategori kustom: ketuk item pertama tepat di area dropdown
        x = int(rect["x"] + rect["width"] / 2)
        y = int(rect["y"] + rect["height"] + 50)
        bot.driver.tap([(x, y)])
    time.sleep(0.4)


def _open_add_product_dialog(bot: AppBot) -> None:
    bot.go_tab("Produk")
    bot.tap_text("+ Tambah", exact=True, timeout=8.0)
    if not bot.is_visible("Simpan Produk", timeout=5.0):
        # Ulangi sekali jika animasi penutupan dialog sebelumnya menelan tap pertama
        bot.tap_if_visible("+ Tambah", exact=True)
    bot.find_text("Simpan Produk", timeout=15.0)


def _close_dialog_batal(bot: AppBot, marker: str = "Simpan Produk") -> None:
    bot.tap_if_visible("Batal", exact=True)
    bot.wait_gone(marker, timeout=5.0)


@pytest.mark.product
def test_tc018_tambah_produk_nama_kosong(logged_in_bot: AppBot) -> None:
    """TC-018: Simpan tambah produk saat nama kosong menampilkan validasi."""
    bot = logged_in_bot
    _open_add_product_dialog(bot)

    bot.fill_edit_by_index(0, "")
    bot.tap_text("Simpan Produk", timeout=6.0)

    assert bot.is_visible("Nama produk wajib diisi", timeout=5.0), (
        "Validasi 'Nama produk wajib diisi' tidak tampil"
    )
    _close_dialog_batal(bot)


@pytest.mark.product
def test_tc019_tambah_produk_stok_awal_negatif(logged_in_bot: AppBot) -> None:
    """TC-019: Field Stok awal memakai digitsOnly sehingga karakter '-' tidak diterima."""
    bot = logged_in_bot
    _open_add_product_dialog(bot)

    # Field 0: Nama, Field 1: Stok awal, Field 2: Stok minimum
    bot.fill_edit_by_index(0, "Produk Uji Negatif")
    bot.fill_edit_by_index(1, "-1")
    fields = bot.edit_fields()
    stok_val = fields[1].text or ""
    assert "-" not in stok_val, f"Stok awal seharusnya menolak '-' (nilai: {stok_val})"
    _close_dialog_batal(bot)


@pytest.mark.product
def test_tc020_tambah_produk_harga_nol() -> None:
    """TC-020: Form tambah produk pada build ini tidak memiliki input field harga."""
    pytest.skip(
        "ProductFormDialog saat ini hanya meminta nama, kategori, satuan, stok awal, "
        "dan stok minimum (tidak ada input harga). Catat hasil di spreadsheet sesuai SRS/PRD."
    )


@pytest.mark.product
@pytest.mark.mutating
def test_tc017_dan_tc021_dan_tc022_lifecycle_produk(logged_in_bot: AppBot) -> None:
    """TC-017, TC-021, TC-022, TC-023: Tambah -> Edit -> Arsip -> Cek Beranda."""
    bot = logged_in_bot
    stamp = int(time.time()) % 100000
    nama_awal = f"QA Kopi {stamp}"
    nama_edit = f"QA Kopi Edit {stamp}"

    # TC-017: Tambah produk baru
    _open_add_product_dialog(bot)
    bot.fill_edit_by_index(0, nama_awal)
    _select_category_in_form(bot)
    bot.fill_edit_by_index(1, "20")
    bot.fill_edit_by_index(2, "5")
    bot.tap_text("Simpan Produk", timeout=6.0)
    bot.wait_gone("Simpan Produk", timeout=15.0)
    assert not bot.is_visible("Simpan Produk"), "Dialog Tambah Produk masih terbuka (validasi gagal)"

    time.sleep(1.0)
    _search_product(bot, nama_awal)
    assert bot.is_visible("Aksi produk", timeout=10.0), (
        f"Produk baru '{nama_awal}' tidak muncul di daftar hasil pencarian"
    )

    # TC-021: Edit nama produk
    _open_first_product_menu(bot)
    bot.tap_text("Edit produk", timeout=6.0)
    bot.find_text("Simpan Perubahan", timeout=8.0)
    bot.fill_edit_by_index(0, nama_edit)
    bot.tap_text("Simpan Perubahan", timeout=6.0)
    bot.wait_gone("Simpan Perubahan", timeout=15.0)

    time.sleep(1.0)
    _search_product(bot, nama_edit)
    assert bot.is_visible("Aksi produk", timeout=10.0), (
        f"Nama produk setelah edit ('{nama_edit}') tidak tampil di daftar"
    )

    # TC-027..TC-030 (dilakukan sekalian pada produk uji sebelum diarsip)
    # TC-028: Stok masuk jumlah 0 ditolak
    _open_first_product_menu(bot)
    bot.tap_text("Catat stok masuk", timeout=6.0)
    bot.find_text("Simpan", timeout=8.0)
    bot.fill_edit_by_index(0, "0")
    bot.tap_text("Simpan", exact=True, timeout=6.0)
    assert bot.is_visible("Jumlah harus lebih dari 0", timeout=5.0), (
        "Validasi jumlah stok masuk 0 tidak tampil"
    )

    # TC-027: Catat stok masuk 10 (20 -> 30)
    bot.fill_edit_by_index(0, "10")
    bot.tap_text("Simpan", exact=True, timeout=6.0)
    time.sleep(1.5)
    _search_product(bot, nama_edit)
    assert bot.is_visible("30", timeout=8.0), "Stok tidak bertambah menjadi 30"

    # TC-030: Koreksi stok turun 30 -> 25 dengan alasan
    _open_first_product_menu(bot)
    bot.tap_text("Koreksi stok", timeout=6.0)
    bot.find_text("Simpan", timeout=8.0)
    bot.fill_edit_by_index(0, "25")
    bot.fill_edit_by_index(1, "rusak")
    bot.tap_text("Simpan", exact=True, timeout=6.0)
    time.sleep(1.5)
    _search_product(bot, nama_edit)
    assert bot.is_visible("25", timeout=8.0), "Stok setelah koreksi tidak menjadi 25"

    # TC-022: Arsipkan produk uji agar data kembali bersih
    _open_first_product_menu(bot)
    bot.tap_text("Arsipkan produk", timeout=6.0)
    bot.tap_text("Arsipkan", exact=True, timeout=6.0)
    time.sleep(1.5)
    _search_product(bot, nama_edit)
    assert not bot.is_visible("Aksi produk", timeout=2.0), (
        f"Produk '{nama_edit}' masih muncul di daftar aktif setelah diarsipkan"
    )
    _search_product(bot, "")

    # TC-023: Cek Beranda bebas error setelah produk diarsipkan
    bot.go_tab("Beranda")
    assert bot.is_visible("Catat Penjualan", timeout=10.0)


@pytest.mark.product
def test_tc026_batal_memilih_gambar(logged_in_bot: AppBot) -> None:
    """TC-026: Buka galeri saat tambah produk lalu tekan Back -> kembali ke form."""
    bot = logged_in_bot
    _open_add_product_dialog(bot)
    if not bot.is_visible("Galeri", timeout=2.0):
        bot.scroll_down(0.35)
    bot.tap_text("Galeri", timeout=6.0)
    time.sleep(1.5)
    bot.driver.back()
    time.sleep(1.0)
    bot.dismiss_system_dialogs()

    assert bot.is_visible("Simpan Produk", timeout=8.0), (
        "Tidak kembali ke form produk setelah membatalkan pemilih gambar"
    )
    _close_dialog_batal(bot)


@pytest.mark.product
def test_tc024_dan_tc025_unggah_gambar() -> None:
    """TC-024 & TC-025: Memerlukan file JPG 1 MB & 6 MB spesifik di galeri HP uji."""
    pytest.skip(
        "TC-024 (<5 MB) dan TC-025 (>5 MB) membutuhkan pemilihan file spesifik di galeri Android."
    )


@pytest.mark.stock
def test_tc029_stok_masuk_negatif(logged_in_bot: AppBot) -> None:
    """TC-029: Input '-' pada jumlah stok masuk ditolak oleh digitsOnly."""
    bot = logged_in_bot
    bot.go_tab("Produk")
    _open_first_product_menu(bot)
    bot.tap_text("Catat stok masuk", timeout=6.0)
    bot.find_text("Simpan", timeout=8.0)
    bot.fill_edit_by_index(0, "-5")
    val = bot.edit_fields()[0].text or ""
    assert "-" not in val, f"Jumlah masuk seharusnya menolak '-', didapat: {val}"
    _close_dialog_batal(bot, "Simpan")


@pytest.mark.stock
def test_tc031_dan_tc032_validasi_koreksi_stok(logged_in_bot: AppBot) -> None:
    """TC-031 & TC-032: Koreksi stok ke nilai sama dan tanpa alasan wajib ditolak."""
    bot = logged_in_bot
    bot.go_tab("Produk")
    _open_first_product_menu(bot)
    bot.tap_text("Koreksi stok", timeout=6.0)
    bot.find_text("Koreksi Stok", timeout=8.0)

    # TC-031 & TC-032: biarkan stok tetap sama & alasan kosong lalu tekan Simpan
    bot.tap_text("Simpan", exact=True, timeout=6.0)
    assert bot.is_visible("Stok baru tidak boleh sama dengan stok tercatat", timeout=5.0), (
        "Validasi stok baru sama dengan stok tercatat tidak tampil (TC-031)"
    )
    assert bot.is_visible("Alasan koreksi wajib diisi", timeout=5.0), (
        "Validasi alasan koreksi wajib diisi tidak tampil (TC-032)"
    )
    _close_dialog_batal(bot, "Koreksi Stok")
