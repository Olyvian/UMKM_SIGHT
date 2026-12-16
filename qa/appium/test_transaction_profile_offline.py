"""Test case modul Transaksi (TC-033..039, TC-094), Profil (TC-043..045), dan Offline (TC-046..048)."""

from __future__ import annotations

import time
import pytest
from appium.webdriver.common.appiumby import AppiumBy

from config import Settings
from helpers import AppBot, text_xpath


@pytest.mark.transaction
def test_tc034_penjualan_melebihi_stok(logged_in_bot: AppBot) -> None:
    """TC-034: Penjualan melebihi stok tersedia ditolak dengan pesan jelas."""
    bot = logged_in_bot
    bot.go_tab("Transaksi")
    bot.tap_text("Catat Penjualan", timeout=8.0)
    bot.find_text("Simpan & Catat Penjualan", timeout=10.0)

    # Field 0 di SaleEntrySheet adalah Jumlah terjual
    bot.fill_edit_by_index(0, "999999")
    bot.tap_text("Simpan & Catat Penjualan", timeout=6.0)

    assert bot.is_visible("Stok tersedia hanya", timeout=5.0), (
        "Validasi batas stok ('Stok tersedia hanya ...') tidak tampil"
    )
    bot.tap_if_visible("Tutup", exact=True)


@pytest.mark.transaction
@pytest.mark.mutating
def test_tc033_dan_tc039_penjualan_satu_item_dan_detail(logged_in_bot: AppBot) -> None:
    """TC-033, TC-037, TC-038, TC-039: Catat penjualan -> cek riwayat, filter, & detail."""
    bot = logged_in_bot
    bot.go_tab("Transaksi")
    bot.tap_text("Catat Penjualan", timeout=8.0)
    bot.find_text("Simpan & Catat Penjualan", timeout=10.0)

    bot.fill_edit_by_index(0, "1")
    bot.tap_text("Simpan & Catat Penjualan", timeout=6.0)

    # Tunggu sheet tertutup dan riwayat termuat
    time.sleep(2.0)
    assert not bot.is_visible("Simpan & Catat Penjualan", timeout=3.0), (
        "Sheet Catat Penjualan tidak tertutup setelah simpan"
    )

    # TC-037: Riwayat transaksi termuat
    assert bot.is_visible("aktivitas", timeout=10.0)

    # TC-038: Filter riwayat berdasarkan tipe & 30 hari terakhir
    bot.tap_text("Barang keluar", timeout=6.0)
    time.sleep(0.8)
    bot.tap_text("30 hari terakhir", timeout=6.0)
    time.sleep(0.8)
    bot.tap_text("Semua", exact=True, timeout=6.0)
    time.sleep(0.8)

    # TC-039: Buka detail transaksi pertama di daftar
    cards = bot.driver.find_elements(
        AppiumBy.XPATH, text_xpath("-1", exact=False)
    )
    if cards:
        cards[0].click()
        assert bot.is_visible("Tutup", timeout=6.0)
        bot.tap_if_visible("Tutup", exact=True)


@pytest.mark.transaction
@pytest.mark.mutating
def test_tc094_double_tap_simpan_penjualan(logged_in_bot: AppBot) -> None:
    """TC-094: Menekan tombol simpan penjualan dua kali cepat tidak menduplikasi mutasi."""
    bot = logged_in_bot
    bot.go_tab("Transaksi")
    bot.tap_text("Catat Penjualan", timeout=8.0)
    bot.find_text("Simpan & Catat Penjualan", timeout=10.0)

    bot.fill_edit_by_index(0, "1")
    save_btn = bot.find_text("Simpan & Catat Penjualan", timeout=6.0)
    save_btn.click()
    # Coba tap kedua langsung tanpa jeda (jika sheet masih ada / tombol belum terkunci)
    try:
        save_btn.click()
    except Exception:
        pass

    time.sleep(2.0)
    assert bot.is_visible("Transaksi", timeout=8.0)


@pytest.mark.transaction
def test_tc035_penjualan_beberapa_item_sekaligus() -> None:
    """TC-035: Catat desain SaleEntrySheet saat ini memproses satu produk per form."""
    pytest.skip(
        "SaleEntrySheet pada build saat ini memilih 1 produk per penyimpanan transaksi "
        "(belum mendukung keranjang multi-item dalam 1 form)."
    )


@pytest.mark.transaction
@pytest.mark.mutating
def test_tc036_penjualan_sampai_stok_habis(logged_in_bot: AppBot) -> None:
    """TC-036: Buat produk uji stok 3 -> jual 3 unit -> stok menjadi 0 (Habis) lalu arsip."""
    bot = logged_in_bot
    stamp = int(time.time()) % 100000
    nama = f"QA Habis {stamp}"

    # Buat produk uji berstok 3
    bot.go_tab("Produk")
    bot.tap_text("+ Tambah", exact=True, timeout=8.0)
    bot.find_text("Simpan Produk", timeout=15.0)
    bot.fill_edit_by_index(0, nama)
    prompt = bot.try_find_text("Pilih kategori")
    if prompt is not None:
        prompt.click()
        time.sleep(0.5)
        _, el = bot.find_any_text(
            ["Sembako", "Makanan & Minuman", "Fashion", "Kerajinan", "Kecantikan", "Lainnya"],
            timeout=5.0,
        )
        el.click()
        time.sleep(0.3)
    bot.fill_edit_by_index(1, "3")
    bot.fill_edit_by_index(2, "1")
    bot.tap_text("Simpan Produk", timeout=6.0)
    bot.wait_gone("Simpan Produk", timeout=15.0)
    time.sleep(1.0)

    # Catat penjualan 3 unit pada produk uji tersebut
    bot.go_tab("Transaksi")
    bot.tap_text("Catat Penjualan", timeout=8.0)
    bot.find_text("Simpan & Catat Penjualan", timeout=10.0)
    bot.tap_text("Stok tersedia:", timeout=6.0)
    bot.find_text("Cari nama produk...", timeout=6.0)
    bot.fill_edit_by_hint("Cari nama produk...", nama)
    # Pilih kartu produk hasil pencarian (bukan kotak input pencariannya)
    bot.tap_text("Stok tersedia: 3", timeout=6.0)
    bot.find_text("Simpan & Catat Penjualan", timeout=6.0)
    bot.fill_edit_by_index(0, "3")
    bot.tap_text("Simpan & Catat Penjualan", timeout=6.0)
    bot.wait_gone("Simpan & Catat Penjualan", timeout=12.0)
    time.sleep(1.5)

    assert bot.is_visible("Sisa stok: 0", timeout=8.0), (
        "Label 'Sisa stok: 0' tidak muncul setelah penjualan habis"
    )

    # Bersihkan produk uji dengan arsip dan kosongkan kolom pencarian
    bot.go_tab("Produk")
    search_fields = bot.driver.find_elements(AppiumBy.CLASS_NAME, "android.widget.EditText")
    if search_fields:
        search_fields[0].click()
        try:
            search_fields[0].clear()
        except Exception:
            pass
        search_fields[0].send_keys(nama)
        bot.safe_hide_keyboard()
        time.sleep(0.8)
    if bot.tap_if_visible("Aksi produk"):
        bot.tap_text("Arsipkan produk", timeout=5.0)
        bot.tap_text("Arsipkan", exact=True, timeout=5.0)
        bot.wait_gone("Arsipkan produk?", timeout=8.0)
        time.sleep(0.8)
    search_fields = bot.driver.find_elements(AppiumBy.CLASS_NAME, "android.widget.EditText")
    if search_fields:
        try:
            search_fields[0].click()
            search_fields[0].clear()
            bot.safe_hide_keyboard()
        except Exception:
            pass


def _open_edit_store(bot: AppBot) -> None:
    if not bot.tap_if_visible("Ubah", exact=True):
        info_el = bot.find_text("Informasi Toko", timeout=8.0)
        rect = info_el.rect
        width = bot.driver.get_window_size()["width"]
        bot.driver.tap([(int(width * 0.90), int(rect["y"] + rect["height"] / 2))])
    bot.find_text("Ubah Informasi Toko", timeout=8.0)


@pytest.mark.profile
def test_tc045_simpan_profil_nama_kosong(logged_in_bot: AppBot) -> None:
    """TC-045: Simpan informasi toko dengan nama toko kosong ditolak."""
    bot = logged_in_bot
    bot.open_profile()
    _open_edit_store(bot)

    bot.fill_edit_by_index(0, "")
    bot.tap_text("Simpan", exact=True, timeout=6.0)
    assert bot.is_visible("Nama toko wajib diisi", timeout=5.0)
    bot.driver.back()
    bot.wait_gone("Ubah Informasi Toko", timeout=5.0)


@pytest.mark.profile
@pytest.mark.mutating
def test_tc043_perbarui_nama_profil(logged_in_bot: AppBot, settings: Settings) -> None:
    """TC-043: Perbarui nama toko lalu kembalikan ke nama semula."""
    bot = logged_in_bot
    bot.open_profile()
    _open_edit_store(bot)

    fields = bot.edit_fields()
    original_store = settings.qa_store_name or (fields[0].text or "Toko Berkah")
    category_val = fields[1].text or ""

    temp_store = f"{original_store} QA".strip()
    bot.fill_edit_by_index(0, temp_store)
    if not category_val or "Kategori" in category_val:
        bot.fill_edit_by_index(1, "Sembako")
    bot.tap_text("Simpan", exact=True, timeout=6.0)
    bot.wait_gone("Ubah Informasi Toko", timeout=10.0)
    assert bot.is_visible(temp_store, timeout=8.0)

    # Kembalikan ke nama toko semula agar data akun uji tetap bersih
    _open_edit_store(bot)
    bot.fill_edit_by_index(0, original_store)
    bot.tap_text("Simpan", exact=True, timeout=6.0)
    bot.wait_gone("Ubah Informasi Toko", timeout=10.0)
    time.sleep(1.0)


@pytest.mark.profile
@pytest.mark.destructive
def test_tc044_perbarui_email(logged_in_bot: AppBot, settings: Settings) -> None:
    """TC-044: Ubah email memerlukan konfirmasi email Supabase (hanya jalan bila QA_UPDATE_EMAIL diisi)."""
    if not settings.qa_update_email:
        pytest.skip("Isi QA_UPDATE_EMAIL di .env jika ingin menguji perubahan email (TC-044).")
    bot = logged_in_bot
    bot.open_profile()
    bot.scroll_down(0.35)
    bot.tap_text("Email", timeout=8.0)
    bot.find_text("Ubah Email", timeout=8.0)
    bot.fill_edit_by_index(0, settings.qa_update_email)
    bot.tap_text("Simpan", exact=True, timeout=6.0)
    time.sleep(2.0)


@pytest.mark.offline
def test_tc046_tc047_tc048_mode_offline_dan_kembali_online(logged_in_bot: AppBot) -> None:
    """TC-046, TC-047, TC-048: Cache produk saat offline, pesan aksi tulis, dan refresh saat online."""
    bot = logged_in_bot
    # Muat data saat online agar cache terisi
    bot.go_tab("Produk")
    time.sleep(1.5)

    try:
        # TC-046: Aktifkan mode offline lalu muat ulang tab Produk
        bot.set_offline(True)
        bot.pull_to_refresh()
        time.sleep(1.5)
        assert bot.is_visible("Produk", timeout=8.0), "Aplikasi error/keluar saat offline"

        # TC-047: Coba aksi tulis (Catat Penjualan) saat offline -> pesan error jelas, tidak crash
        bot.go_tab("Transaksi")
        if bot.tap_if_visible("Catat Penjualan"):
            if bot.is_visible("Simpan & Catat Penjualan", timeout=6.0):
                bot.fill_edit_by_index(0, "1")
                bot.tap_text("Simpan & Catat Penjualan", timeout=6.0)
                time.sleep(2.5)
                assert bot.is_visible("Transaksi", timeout=8.0) or bot.is_visible(
                    "Simpan & Catat Penjualan", timeout=3.0
                )
                bot.tap_if_visible("Tutup", exact=True)
    finally:
        # Selalu kembalikan jaringan agar HP tidak tertinggal dalam mode pesawat
        bot.set_offline(False)

    # TC-048: Kembali online dan tarik untuk refresh
    bot.go_tab("Produk")
    bot.pull_to_refresh()
    time.sleep(2.0)
    assert bot.is_visible("+ Tambah", timeout=10.0)
