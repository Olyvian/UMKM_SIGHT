# Pengujian Otomatis Appium — UMKM Sight Mobile

Suite pengujian end-to-end berbasis **Python + Pytest + Appium (`UiAutomator2`)** untuk menguji skenario QA bagian **Abdul Muid** (`TC-001`–`TC-013`, `TC-017`–`TC-039`, `TC-043`–`TC-048`, `TC-078`–`TC-080`, `TC-094`).

## 1. Prasyarat

1. Android SDK (`D:\Android`) & `adb` aktif di `PATH` (`adb devices` terbaca `device`).
2. Appium Server v4 + driver `uiautomator2` terpasang:
   ```powershell
   npm install -g appium
   appium driver install uiautomator2
   ```
3. Dependensi Python terpasang:
   ```powershell
   python -m pip install -r qa\appium\requirements.txt
   ```
4. Aplikasi debug (`id.ac.polinema.umkm_sight_mobile`) sudah terpasang di HP/emulator.

## 2. Konfigurasi Kredensial Uji

Salin `.env.example` menjadi `.env`:

```powershell
Copy-Item qa\appium\.env.example qa\appium\.env
```

Lalu isi minimal `QA_EMAIL` dan `QA_PASSWORD` dengan akun uji aktif di `qa\appium\.env`.

## 3. Menjalankan Pengujian

**Terminal 1** — jalankan Appium server (biarkan tetap terbuka):

```powershell
appium
```

**Terminal 2** — pindah ke folder `qa\appium` dan jalankan `pytest`:

```powershell
cd D:\Projects\UMKM_SIGHT\qa\appium

# Jalankan semua tes Autentikasi dulu (disarankan)
pytest test_auth.py

# Jalankan satu test case spesifik berdasarkan ID
pytest -k tc003

# Jalankan tes non-destruktif saja (aman tanpa mengubah/menghapus data permanen)
pytest -m "not destructive"

# Jalankan modul Produk & Stok
pytest test_product_stock.py

# Jalankan modul Transaksi, Profil, & Offline
pytest test_transaction_profile_offline.py
```

Screenshot otomatis disimpan di `qa/appium/screenshots/` setiap kali ada test case yang **Fail**.
