<p align="center">
  <img src="docs/logo-umkm-sight.png" alt="UMKM Sight" width="340" />
</p>

<p align="center">
  <strong>Sistem Prediksi &amp; Analisis Stok UMKM Berbasis Mobile Application dengan Time Series Forecasting</strong>
</p>

UMKM Sight adalah aplikasi manajemen inventaris dan peramalan stok untuk pemilik UMKM. Aplikasi ini mencatat transaksi keluar/masuk barang, memantau ketahanan stok secara *real-time*, dan memproyeksikan kebutuhan stok **7–30 hari ke depan** menggunakan layanan Machine Learning (*Time Series Forecasting*) agar pemilik toko dapat melakukan *restock* sebelum kehabisan barang.

> Proyek PBL Semester 5 — Politeknik Negeri Malang.

---

## Fitur Utama

- **Aplikasi Mobile (`mobile/`):**
  - Splash *motion logo*, *onboarding* interaktif 3 slide, autentikasi Email & **Google Sign-In**, lupa kata sandi, serta manajemen profil & toko (`OWNER`).
  - CRUD produk & kategori, upload foto produk (kamera/galeri), pencatatan stok masuk, penjualan atomik (`record_sale`, `record_stock_in`), koreksi stok, dan riwayat mutasi stok.
  - Analitik & proyeksi permintaan **7 / 14 / 30 hari** dengan grafik interaktif dan fitur **Hitung Ulang Prediksi** *on-demand*.
  - Pusat notifikasi stok menipis/habis dan pengingat *restock* otomatis (terintegrasi FCM & Supabase Edge Function).
- **Layanan Machine Learning (`ml-service/`):**
  - Pipeline *Time Series Forecasting* multi-model (`SARIMA`, `SARIMA-Trend`, `Holt-Winters`, `Moving Average`, `Naive`) dengan metrik evaluasi **MAPE, RMSE, MAE** (target **MAPE ≤ 20%**).
  - REST API FastAPI (`GET /health`, `POST /predict`, `POST /sync-store/{store_id}`, `POST /train`) beserta dukungan Docker & CI build image ke GHCR.
- **Database & Edge Functions (`supabase/`):**
  - Skema PostgreSQL, migrasi, Row Level Security (RLS), RPC transaksi atomik (`supabase/sql/`), serta Edge Function `daily-forecast-notify` (`supabase/functions/`).
- **Web Panel Admin (`web-admin/`):**
  - Dasbor ringkasan lintas toko, manajemen pengguna (`OWNER`/`ADMIN`), daftar toko, pemantauan performa model ML, log notifikasi (+ ekspor CSV), dan audit log admin.

---

## Teknologi yang Digunakan

| Komponen | Teknologi |
|---|---|
| Mobile App | Flutter (Dart), `go_router`, `flutter_bloc`, `supabase_flutter`, `google_sign_in`, `video_player`, `firebase_messaging` |
| Database & BaaS | Supabase (PostgreSQL, Auth, Storage, Row Level Security, RPC, Edge Functions) |
| ML Service | Python 3.11, FastAPI, Uvicorn, `statsmodels`, `scikit-learn`, `pandas`, Docker |
| Web Admin | Next.js 15 (App Router), TypeScript, Tailwind CSS, `@supabase/ssr` |

---

## Struktur Proyek

```text
UMKM_SIGHT/
├── mobile/          # Aplikasi Flutter (Android & Web)
├── ml-service/      # Pipeline ML (umkm_ml), FastAPI server, Dockerfile, dan pytest
├── supabase/        # Edge Functions (functions/) dan skema/migrasi SQL (sql/)
├── web-admin/       # Panel Admin Web Next.js 15 + migrasi RLS/RPC Admin
├── docs/            # Dokumentasi proyek, PRD, GAP analysis, dan OpenAPI
└── qa/              # Artefak pengujian (test plan, test cases, bug log)
```

---

## Cara Menjalankan Proyek

### 1. Database & Edge Function (`supabase/`)
Jalankan skrip SQL berikut di **Supabase SQL Editor** secara berurutan:
1. `supabase/sql/schema.sql`
2. `supabase/sql/migration_admin_access.sql`
3. `supabase/sql/migration_profile_store_media.sql`
4. `supabase/sql/migration_record_sale_date.sql`
5. `supabase/sql/migration_gap5_daily_notify.sql`
6. `web-admin/supabase/admin_policies.sql` & `web-admin/supabase/admin_rpc.sql`

### 2. ML Service (`ml-service/`)
```powershell
cd ml-service
python -m venv ..\.venv
..\.venv\Scripts\pip.exe install -r requirements.txt
..\.venv\Scripts\python.exe -m uvicorn api.main:app --reload --host 0.0.0.0 --port 8000
```
Dokumentasi API interaktif tersedia di `http://localhost:8000/docs`. Untuk endpoint admin (`/train`, `/sync-store`), salin `.env.example` menjadi `.env` dan isi kredensial Supabase + `ML_API_SECRET`.

### 3. Web Panel Admin (`web-admin/`)
```powershell
cd web-admin
# Salin .env.example menjadi .env.local lalu isi NEXT_PUBLIC_SUPABASE_URL & NEXT_PUBLIC_SUPABASE_ANON_KEY
npm install
npm run dev
```
Buka `http://localhost:3000` dan masuk menggunakan akun dengan `role = 'ADMIN'`.

### 4. Aplikasi Mobile (`mobile/`)
```powershell
cd mobile
# Salin env.example.json menjadi env.json lalu isi SUPABASE_URL, SUPABASE_ANON_KEY, ML_API_URL, dan GOOGLE_WEB_CLIENT_ID
flutter pub get
flutter run --dart-define-from-file=env.json
```
Untuk membangun APK rilis:
```powershell
flutter build apk --release --dart-define-from-file=env.json
```

---

## Tim Pengembang

| Nama | NIM | Peran |
|---|---|---|
| Muhammad Christiano Olyvian Barini | 244107020169 | Ketua Tim & QA/Penguji |
| Abdul Muid | 244107020006 | ML Engineer & Arsitek Sistem (Backend) |
| Farrel Andika Chandra | 244107020168 | Pengembang Utama (Mobile App Flutter) |
| Abelas Solihin | 244107020052 | Sekretaris & Dokumentator |
