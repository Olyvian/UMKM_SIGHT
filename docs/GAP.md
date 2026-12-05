# Analisis Kekurangan (Gap Analysis) & Panduan Pengerjaan — UMKM Sight

> Dokumen ini merangkum seluruh komponen yang masih kurang pada proyek **UMKM Sight** berdasarkan audit langsung repositori, menjelaskan latar belakang mengapa `backend/` kosong dan **Web Admin** belum dibuat, serta menyediakan **panduan pengerjaan lengkap langkah demi langkah** dari backend, ML API, notifikasi otomatis, website admin, perbaikan aplikasi Flutter, hingga QA & dokumentasi.

---

## Daftar Isi

1. [Ringkasan Kondisi Saat Ini (Rancangan vs Implementasi)](#1-ringkasan-kondisi-saat-ini-rancangan-vs-implementasi)
2. [Kenapa Backend Kosong & Web Admin Belum Ada?](#2-kenapa-backend-kosong--web-admin-belum-ada)
3. [Pilihan Arah Arsitektur Backend](#3-pilihan-arah-arsitektur-backend)
4. [Daftar Lengkap Kekurangan (Gap Matrix)](#4-daftar-lengkap-kekurangan-gap-matrix)
5. [Urutan Pengerjaan (Roadmap & Dependensi)](#5-urutan-pengerjaan-roadmap--dependensi)
6. [Panduan Pengerjaan Detail (Step-by-Step)](#6-panduan-pengerjaan-detail-step-by-step)
   - [Tahap 1: Database & RLS Policy untuk Role Admin](#tahap-1-database--rls-policy-untuk-role-admin)
   - [Tahap 2: ML Service Live API (FastAPI) + Optimasi Model](#tahap-2-ml-service-live-api-fastapi--optimasi-model)
   - [Tahap 3: Orkestrasi Scheduler & Automated Push Notification (FCM)](#tahap-3-orkestrasi-scheduler--automated-push-notification-fcm)
   - [Tahap 4: Website Panel Admin](#tahap-4-website-panel-admin)
   - [Tahap 5: Melengkapi Fitur Aplikasi Flutter (Mobile & Web)](#tahap-5-melengkapi-fitur-aplikasi-flutter-mobile--web)
   - [Tahap 6: QA, CI/CD, dan Sinkronisasi Dokumentasi](#tahap-6-qa-cicd-dan-sinkronisasi-dokumentasi)
7. [Pembagian Tugas Tim & Checklist Selesai (DoD)](#7-pembagian-tugas-tim--checklist-selesai-dod)

---

## 1. Ringkasan Kondisi Saat Ini (Rancangan vs Implementasi)

| Komponen | Rancangan Awal (`README.md` / `PRD.md`) | Kondisi Aktual di Repo | Status |
|---|---|---|---|
| **Backend Utama** | Laravel REST API di `backend/` | `backend/` kosong (hanya `.gitkeep`); digantikan sebagian oleh **Supabase** (`mobile/supabase/schema.sql`) | ⚠️ Parsial (Pivot ke Supabase) |
| **Database** | PostgreSQL | Supabase PostgreSQL (13 tabel, RPC atomik, view, RLS owner) | ✅ Sudah matang (kurang policy Admin) |
| **ML Pipeline** | Python (ARIMA/SARIMA/Prophet) | `ml-service/src/umkm_ml/` jalan untuk 20 produk + 40 unit test | ⚠️ Belum ada REST API & `load_model()` |
| **ML Service API** | FastAPI (`POST /predict`, `POST /train`) | Belum ada; sinkronisasi masih manual lewat `scripts/sync_to_supabase.py` → `sync_forecasts.sql` | ❌ Belum ada |
| **Scheduler & Push Notification** | Laravel Scheduler + FCM | Tabel `notifications` & `device_tokens` ada, tetapi worker/cron & FCM belum terpasang | ❌ Belum ada |
| **Website Panel Admin** | Panel Admin Laravel (4 use case Admin) | Belum ada sama sekali; admin sementara lewat Supabase SQL Editor | ❌ Belum ada |
| **Aplikasi Flutter** | Mobile Android (Login, Dashboard, Produk, Transaksi, Analitik, Notifikasi) | Auth, Home, Produk, Transaksi, Analitik sudah tersambung Supabase; Notifikasi, simpan edit Profil/Toko, CRUD Kategori/Supplier belum selesai | ⚠️ Sebagian selesai |
| **QA & CI/CD** | Test plan, 20+ test case, bug log, CI | `qa/` dan `.github/` masih kosong (`.gitkeep`) | ❌ Belum ada |

---

## 2. Kenapa Backend Kosong & Web Admin Belum Ada?

### A. Alasan `backend/` Tidak Ada
1. **Pivot ke Supabase (BaaS):** Agar aplikasi Flutter cepat tersambung ke database sungguhan, Auth, CRUD, Storage gambar, dan transaksi stok atomik (`record_sale`, `record_stock_in`, `adjust_stock`) langsung diimplementasikan memakai **Supabase + PostgreSQL RPC + RLS** di `mobile/supabase/schema.sql`.
2. **Dampaknya:** Peran CRUD & Auth memang sudah tergantikan oleh Supabase, **tetapi** tiga peran backend server yang tidak bisa dikerjakan oleh klien Flutter masih bolong:
   - **Inferensi & Retrain ML secara real-time** (memanggil Python ML Service lewat HTTP).
   - **Penjadwal otomatis (cron harian)** untuk menghitung ulang prediksi dan mengecek ambang batas stok.
   - **Pengiriman Push Notification (FCM)** yang membutuhkan kunci rahasia server (`service_role` / Firebase Admin SDK).

### B. Alasan Website Admin Belum Dibuat
1. **Lingkup MVP fokus ke Pemilik UMKM (Mobile):** Di `docs/prd/PRD.md`, pengguna utama MVP adalah Pemilik UMKM di Android; multi-role/admin masuk prioritas P2.
2. **Ketergantungan pada Laravel:** Di UML (`README.md` Sequence 3.5), Panel Admin dirancang menempel di **Laravel**. Karena Laravel tidak jadi dibuat, panel adminnya ikut tidak terbuat.
3. **Pengelolaan sementara di Supabase Dashboard:** Di `mobile/supabase/schema.sql`, komentar secara eksplisit menyebut role `ADMIN` dan tabel `ml_models` diatur manual via SQL Editor. Folder `mobile/web/` juga hanya template default `flutter create`, bukan aplikasi web admin.

---

## 3. Pilihan Arah Arsitektur Backend

Sebelum mulai coding, kunci terlebih dahulu salah satu opsi arsitektur berikut:

| Aspek | **Opsi A: Hybrid Supabase + FastAPI + Web Admin (Direkomendasikan)** | **Opsi B: Backend Laravel Penuh + Panel Admin Laravel** |
|---|---|---|
| **Usaha migrasi** | **Rendah** — semua `schema.sql`, RPC, RLS, dan kode `supabase_flutter` tetap terpakai | **Sangat tinggi** — seluruh repository Flutter harus ditulis ulang dari `supabase_flutter` ke REST API (`dio`) |
| **Waktu pengerjaan** | Cepat, realistis untuk target PBL | Lama, berisiko merusak fitur mobile yang sudah jalan |
| **Kesesuaian UML/PRD** | Perlu pembaruan kecil di `README.md` & UML (ganti kotak "Laravel" menjadi "Supabase + FastAPI") | Cocok 100% dengan UML lama, tapi harus membangun ulang Auth, CRUD, migrasi, storage dari nol |
| **Pemenuhan semua fitur** | 100% terpenuhi (ML live, Scheduler, FCM, Web Admin) | 100% terpenuhi |

### Arsitektur Target (Opsi A — Hybrid Supabase + FastAPI)

```mermaid
flowchart LR
    M["Flutter Mobile App<br/>(Pemilik UMKM)"] -->|Auth, CRUD, RPC| SB["Supabase<br/>(PostgreSQL + Auth + Storage + RLS)"]
    W["Web Panel Admin<br/>(Next.js / React / Vue)"] -->|Admin Auth + Query| SB
    W -->|Pantau & Retrain Model| ML["FastAPI ML Service<br/>(ml-service/api/)"]
    SB -->|Edge Function / pg_cron| ML
    ML -->|Upsert forecasts & ml_models<br/>via service_role| SB
    SB -->|Edge Function / Worker| FCM["Firebase Cloud Messaging"]
    FCM -->|Push Notification| M
```

> **Catatan:** Panduan langkah demi langkah di bawah menggunakan **Opsi A** karena paling efisien dan tidak membuang kode yang sudah bekerja. Jika tim tetap memilih **Opsi B (Laravel)**, catatan penyesuaiannya disertakan pada bagian akhir Tahap 2 & Tahap 4.

---

## 4. Daftar Lengkap Kekurangan (Gap Matrix)

| ID | Kategori | Kekurangan | Lokasi Terkait | Prioritas |
|---|---|---|---|---|
| **GAP-01** | Database / Keamanan | Belum ada RLS policy & RPC khusus role `ADMIN` untuk melihat semua user, toko, dan log notifikasi | `mobile/supabase/schema.sql` | **P0** |
| **GAP-02** | Backend ML | Model `.pkl` (208 MB) hanya ditulis (`pickle.dump`), belum pernah di-load ulang (`load_model()`) | `ml-service/src/umkm_ml/pipeline.py` | **P0** |
| **GAP-03** | Backend ML | Belum ada REST API FastAPI (`GET /health`, `POST /predict`, `POST /train`) | `ml-service/api/` (belum ada) | **P0** |
| **GAP-04** | Backend ML | Belum ada metadata versi model (`trained_at`, `pipeline_version`, `data_last_date`) & Docker | `ml-service/` | **P1** |
| **GAP-05** | Backend / Notifikasi | Belum ada Scheduler harian (auto-forecast + deteksi stockout) & pengiriman FCM | `supabase/functions/` atau `backend/` | **P0** |
| **GAP-06** | Web Admin | Belum ada website Panel Admin untuk 4 use case Admin (UC20–UC23) | `web-admin/` (belum ada) | **P0** |
| **GAP-07** | Mobile Flutter | Ikon lonceng notifikasi kosong (`onPressed: () {}`), belum ada halaman Pusat Notifikasi & Konfirmasi Restock | `mobile/lib/presentasion/widgets/app_shell.dart` | **P0** |
| **GAP-08** | Mobile Flutter | Edit Profil, Edit Info Toko, dan Ganti Kata Sandi belum tersimpan ke Supabase (masih `setState` lokal) | `mobile/lib/presentasion/screens/profile_screens.dart` | **P0** |
| **GAP-09** | Mobile Flutter | Integrasi `firebase_messaging` & penyimpanan `device_tokens` belum ada | `mobile/pubspec.yaml`, `mobile/lib/` | **P1** |
| **GAP-10** | Mobile Flutter | Belum ada UI CRUD Kategori & Supplier (tabel sudah ada di DB) | `mobile/lib/features/` | **P1** |
| **GAP-11** | Flutter Web | Jika aplikasi toko juga dibuka di browser: layout belum responsif desktop & routing tab belum berbasis URL `go_router` | `mobile/lib/core/router/app_router.dart`, `app_shell.dart` | **P2** |
| **GAP-12** | QA & CI/CD | `qa/test-plan/`, `qa/test-cases/`, `qa/bug-log/` dan `.github/workflows/` masih kosong | `qa/`, `.github/` | **P0** |
| **GAP-13** | Dokumentasi | `README.md` & `docs/uml/` belum sinkron dengan implementasi (masih menyebut Laravel & UCI Online Retail) | `README.md`, `docs/uml/`, `docs/api/` | **P1** |

---

## 5. Urutan Pengerjaan (Roadmap & Dependensi)

Kerjakan sesuai urutan dependensi agar tidak saling memblokir:

```text
[Tahap 1: SQL Admin RLS & RPC] ──────────────────────┐
                                                      ▼
[Tahap 2: FastAPI ML + load_model()] ──▶ [Tahap 3: Scheduler & FCM] ──▶ [Tahap 4: Website Admin]
                                                      ▲
[Tahap 5: Perbaikan Flutter (Notifikasi, Profil, FCM)]┘ (bisa dikerjakan paralel sejak awal)
                                                      │
                                                      ▼
                                       [Tahap 6: QA, CI/CD, Update Dokumen]
```

---

## 6. Panduan Pengerjaan Detail (Step-by-Step)

### Tahap 1: Database & RLS Policy untuk Role Admin

**Tujuan:** Membuat akun dengan `profiles.role = 'ADMIN'` benar-benar bisa membaca dan mengelola data lintas toko dengan aman, tanpa membocorkan data antar-`OWNER`.

**File yang dibuat/diubah:**
- Buat migrasi baru: `mobile/supabase/migration_admin_access.sql` (lalu gabungkan ke `mobile/supabase/schema.sql`).

**Langkah Pengerjaan:**
1. **Buat fungsi helper `is_admin()`** di PostgreSQL:
   ```sql
   create or replace function public.is_admin()
   returns boolean
   language sql
   stable
   security definer
   set search_path = ''
   as $$
     select exists (
       select 1 from public.profiles
       where id = (select auth.uid())
         and role = 'ADMIN'
         and is_active = true
     );
   $$;

   revoke all on function public.is_admin() from public, anon;
   grant execute on function public.is_admin() to authenticated;
   ```
2. **Tambahkan RLS Policy khusus Admin** pada tabel yang dibutuhkan 4 use case Admin (UC20–UC23):
   - `profiles` & `stores`: Admin boleh `SELECT` semua baris.
   - `notifications`: Admin boleh `SELECT` semua log notifikasi (UC23).
   - `products`, `forecasts`, `ml_models`: Admin boleh `SELECT` semua baris untuk memantau performa model & agregasi sistem (UC21).
   ```sql
   create policy "profiles_admin_select_all" on public.profiles
     for select to authenticated using (public.is_admin());

   create policy "stores_admin_select_all" on public.stores
     for select to authenticated using (public.is_admin());

   create policy "notifications_admin_select_all" on public.notifications
     for select to authenticated using (public.is_admin());

   create policy "forecasts_admin_select_all" on public.forecasts
     for select to authenticated using (public.is_admin());
   ```
3. **Buat RPC aman untuk aksi Admin** (jangan beri `UPDATE` bebas pada kolom sensitif ke role `authenticated`):
   - `admin_set_user_active(p_user_id uuid, p_is_active boolean)` → cek `if not public.is_admin() then raise exception 'FORBIDDEN'`, lalu update `profiles.is_active`.
   - `admin_activate_ml_model(p_model_id uuid)` → nonaktifkan model lama dan aktifkan `p_model_id`.
   - `admin_list_users()` → mengembalikan daftar user (`profiles` join `stores` + email dari `auth.users` via `security definer` khusus admin).
4. **Buat 1 akun Admin untuk pengujian** via SQL Editor:
   ```sql
   update public.profiles set role = 'ADMIN'
   where id = (select id from auth.users where email = 'admin@umkmsight.local');
   ```
5. **Verifikasi:** Login sebagai `OWNER` (pastikan tetap hanya melihat tokonya sendiri), lalu login sebagai `ADMIN` (pastikan bisa memanggil `admin_list_users()` dan membaca semua `notifications` & `ml_models`).

---

### Tahap 2: ML Service Live API (FastAPI) + Optimasi Model

**Tujuan:** Mengubah `ml-service/` dari skrip offline menjadi layanan backend ML real-time dengan waktu respons `< 5 detik` sesuai target PRD.

**File yang dibuat/diubah:**
- `ml-service/requirements.txt` (aktifkan `fastapi`, `uvicorn`, `pydantic`, `python-dotenv`)
- `ml-service/src/umkm_ml/registry.py` (baru — simpan & muat model ringan)
- `ml-service/src/umkm_ml/pipeline.py` (perkecil artefak model, tambah metadata `trained_at`, `pipeline_version`, `lower_80`, `upper_80`)
- `ml-service/api/main.py` dan `ml-service/api/schemas.py` (baru — FastAPI app)
- `ml-service/Dockerfile` dan `ml-service/docker-compose.yml` (baru)

**Langkah Pengerjaan:**
1. **Aktifkan dependensi API** di `ml-service/requirements.txt` dan instal:
   ```powershell
   cd ml-service
   python -m pip install fastapi uvicorn pydantic python-dotenv
   ```
2. **Tutup Celah 1 — Buat `registry.py` (`save_model` & `load_model`):**
   - Simpan parameter model / fitted lightweight object (hindari menyimpan full statsmodels result object + seluruh residual/data mentah yang membuat 1 file `.pkl` menjadi ~10 MB). Target: 1 model `< 1 MB`.
   - Tambahkan cache in-memory (`@lru_cache` atau `dict`) di `registry.py` supaya request `/predict` berikutnya langsung inferensi dalam hitungan milidetik (`< 500 ms`).
3. **Tutup Celah 2 & 3 — Prediction Interval & Versioning di `pipeline.py`:**
   - Tambahkan field `lower_bound` dan `upper_bound` (interval kepercayaan 80%) ke output forecast.
   - Tambahkan `trained_at`, `data_last_date`, `pipeline_version` ke metadata evaluasi.
4. **Bangun FastAPI di `ml-service/api/main.py`:**
   Sediakan minimal 4 endpoint:
   - `GET /health` → cek status service + jumlah model yang ter-load (`200 OK`).
   - `POST /predict` → terima `{ product_id, store_id, horizon_days, current_stock, lead_time_days, history? }`. Panggil model dari `registry.py` (jangan latih ulang dari nol). Kembalikan prediksi harian + `days_until_stockout` + `should_alert` + metrik model. Jika riwayat `< 28 hari`, kembalikan status `insufficient_data` (bukan angka karangan).
   - `POST /sync-store/{store_id}` → ambil data transaksi terbaru dari Supabase (via `SUPABASE_SERVICE_ROLE_KEY`), jalankan prediksi untuk semua produk aktif toko tersebut, tulis hasilnya ke `forecasts` & `forecast_details`, lalu panggil RPC `refresh_forecast_stockout()`.
   - `POST /train` → dilindungi header `X-Admin-Api-Key` / verifikasi JWT Supabase role `ADMIN`. Menjalankan pelatihan ulang dari data transaksi terbaru di Supabase, menghitung MAPE/RMSE/MAE, menyimpan ke `ml_models`, dan hanya mengaktifkan model baru (`is_active = true`) jika memenuhi syarat (mis. `MAPE <= 20%` atau lebih baik dari model aktif).
5. **Lindungi Endpoint dengan Autentikasi:**
   - Validasi JWT Supabase (Bearer token) atau shared secret internal (`ML_API_SECRET`) agar endpoint `/train` dan `/sync-store` tidak bisa dipanggil publik secara sembarangan.
6. **Ekspor Dokumentasi API & Uji:**
   - Jalankan `uvicorn api.main:app --reload --port 8000`.
   - Buka `http://localhost:8000/docs` (Swagger UI), simpan skema `openapi.json` ke `docs/api/openapi.json`.
   - Tambahkan unit test API (`ml-service/tests/test_api.py`) menggunakan `fastapi.testclient.TestClient` dan ukur response time (`< 5 detik`).

> **Catatan jika memilih Opsi B (Laravel):** Buat proyek Laravel di `backend/` (`composer create-project laravel/laravel backend`), pasang Laravel Sanctum, buat migrasi & controller untuk 14 endpoint di `docs/prd/PRD.md` bagian 10, lalu Laravel memanggil FastAPI (`http://ml-service:8000/predict`) melalui `Http::post(...)`.

---

### Tahap 3: Orkestrasi Scheduler & Automated Push Notification (FCM)

**Tujuan:** Mewujudkan fitur utama *Automated Push Notification* saat stok diprediksi habis dalam ambang batas (`alert_threshold_days`), tanpa spamming notifikasi duplikat.

**Komponen yang dibuat:**
- Pilihan 1 (Recommended untuk Opsi A): **Supabase Edge Function** (`supabase/functions/daily-forecast-notify/index.ts`) + **`pg_cron`** di Supabase, ATAU **APScheduler / Cron Job** di dalam `ml-service` / server backend.
- Konfigurasi **Firebase Project** (Firebase Cloud Messaging HTTP v1 API).

**Langkah Pengerjaan:**
1. **Siapkan Firebase Cloud Messaging (FCM):**
   - Buat project di Firebase Console → tambahkan aplikasi Android (`google-services.json` ditaruh di `mobile/android/app/`).
   - Buat Service Account key (JSON) untuk mengirim push via FCM HTTP v1 API. Simpan kredensial di environment variable server/Edge Function (**jangan pernah di-commit ke Git**).
2. **Alur Job Harian (`daily-forecast-notify`):**
   Setiap hari pukul `07:00 WIB` (atau dipicu manual dari Panel Admin):
   1. Ambil semua toko aktif dari `public.stores`.
   2. Untuk setiap toko, panggil FastAPI `POST /sync-store/{store_id}` agar tabel `forecasts` dan `days_until_stockout` selalu terbaru.
   3. Jalankan query/RPC `public.restock_alert_candidates(p_alert_days => store.alert_threshold_days)` (fungsi ini **sudah ada** di `mobile/supabase/schema.sql` baris 643!).
   4. Untuk tiap produk dengan `needs_restock = true`:
      - **Deduplikasi:** Cek apakah sudah ada baris di `public.notifications` untuk `product_id` yang sama dengan `is_read = false` dalam 24 jam terakhir. Jika sudah ada, lewati agar tidak spam.
      - Jika belum ada: `INSERT` ke `public.notifications` (`type = 'RESTOCK_ALERT'`).
      - Ambil `fcm_token` user dari `public.device_tokens`.
      - Kirim push notification ke FCM dengan payload `title`, `body` (`"Stok Beras 5kg diprediksi habis dalam 3 hari"`), dan `data: { product_id, notification_id }`.
3. **Verifikasi:**
   - Uji dengan produk yang stoknya dibuat rendah / habis.
   - Pastikan baris masuk ke `public.notifications`, push muncul di HP/emulator Android, dan menjalankan job kedua kalinya tidak mengirim notifikasi duplikat.

---

### Tahap 4: Website Panel Admin

**Tujuan:** Membuat tampilan web khusus **Admin** sesuai 4 Use Case Admin pada UML (`README.md` UC20–UC23 & Sequence 3.5).

**Pilihan Stack Web Admin:**
- **Next.js (React + TypeScript + Tailwind CSS)** atau **Vite + React** di folder baru `web-admin/` (paling cepat, mudah terhubung ke `@supabase/supabase-js` + Chart library seperti `recharts`, dan gampang di-deploy ke Vercel/Netlify).
- *(Alternatif jika Opsi B: **Laravel Filament** di `backend/`.)*

**Struktur Halaman Wajib di `web-admin/`:**

| Halaman | Use Case UML | Fitur & Sumber Data |
|---|---|---|
| **1. Login Admin** | UC02 | Login dengan Supabase Auth; cek `profiles.role === 'ADMIN'`. Jika `OWNER` mencoba masuk, tolak dan logout otomatis. |
| **2. Dashboard Ringkasan** | Overview | KPI global: Total UMKM terdaftar, Total produk dipantau, Total produk status `HABIS`/`RESTOCK`, Model ML aktif & MAPE terakhir, Status health FastAPI (`GET /health`). |
| **3. Kelola Akun Pengguna** | UC20 | Tabel semua user & tokonya (`admin_list_users`), pencarian/filter, tombol **Aktifkan / Nonaktifkan Akun** (`admin_set_user_active`), detail toko & jumlah produk/transaksi. |
| **4. Performa & Retrain Model ML** | UC21 & UC22 | Tabel riwayat `ml_models` (algoritma, versi, MAPE, RMSE, MAE, `trained_at`, status aktif), grafik perbandingan metrik antar versi, tombol **"Latih Ulang Model"** (`POST /train` ke FastAPI) lengkap dengan status progress & validasi ambang `MAPE <= 20%`, serta tombol aktivasi/rollback model (`admin_activate_ml_model`). |
| **5. Log Notifikasi & Scheduler** | UC23 | Tabel riwayat seluruh `notifications` (user/toko, produk, tipe alert, pesan, waktu kirim, status dibaca), filter berdasarkan tanggal/tipe, dan tombol **"Jalankan Cek Stok & Kirim Alert Sekarang"** (trigger manual untuk demo). |

**Langkah Pengerjaan `web-admin/`:**
1. Inisialisasi proyek:
   ```powershell
   npx create-next-app@latest web-admin --typescript --tailwind --eslint --app
   cd web-admin
   npm install @supabase/supabase-js lucide-react recharts
   ```
2. Konfigurasi `.env.local` (dan sediakan `.env.example`):
   ```env
   NEXT_PUBLIC_SUPABASE_URL=https://xxx.supabase.co
   NEXT_PUBLIC_SUPABASE_ANON_KEY=xxx
   NEXT_PUBLIC_ML_API_URL=http://localhost:8000
   ```
3. Buat middleware / route guard yang memeriksa session Supabase + `profiles.role == 'ADMIN'`.
4. Bangun 5 halaman di atas satu per satu dan uji dengan akun `ADMIN` vs akun `OWNER`.

---

### Tahap 5: Melengkapi Fitur Aplikasi Flutter (Mobile & Web)

Bagian ini menutup kekurangan yang masih ada di folder `mobile/`.

#### 5.1. Pusat Notifikasi & Konfirmasi Restock (GAP-07)
- **Buat fitur baru:** `mobile/lib/features/notifications/`
  - `data/models/notification_item.dart`
  - `data/repositories/notification_repository.dart`:
    - `fetchNotifications()` → `SELECT` dari `notifications` join `products(name, stock_code, current_stock, unit)` urut `sent_at desc`.
    - `fetchUnreadCount()` → hitung jumlah `is_read = false` untuk badge merah di ikon lonceng.
    - `markAsRead(id)` → `UPDATE notifications SET is_read = true, read_at = now() WHERE id = id`.
  - `presentation/pages/notifications_page.dart`:
    - Daftar alert dengan status dibaca/belum dibaca, filter (Semua / Belum dibaca).
    - Tombol aksi langsung **"Catat Restock"** yang membuka `StockInSheet` / `StockInDialog` untuk produk terkait dan otomatis menandai notifikasi sebagai dibaca setelah restock berhasil (sesuai Activity Diagram 4.4).
- **Sambungkan ikon lonceng** di `mobile/lib/presentasion/widgets/app_shell.dart` (baris 134–144): ganti `onPressed: () {}` agar membuka `NotificationsPage` dan tampilkan badge angka unread.

#### 5.2. Simpan Edit Profil, Info Toko, Preferensi & Ganti Password ke Supabase (GAP-08)
Di `mobile/lib/presentasion/screens/profile_screens.dart` (baris 68–135), saat ini perubahan hanya `setState` lokal:
- Tambahkan method di `mobile/lib/features/auth/data/repositories/auth_repository.dart`:
  - `updateProfile({required String name})` → `supabase.from('profiles').update({'name': name}).eq('id', userId)`.
  - `updateStore({required String storeName, String? address, String? phone})` → `supabase.from('stores').update(...).eq('user_id', userId)`.
  - `updateNotificationPrefs({required bool lowStock, required bool outOfStock, required bool weeklyReport, required int thresholdDays})` → update kolom `notify_*` & `alert_threshold_days` di `public.stores` (kolomnya sudah ada di `schema.sql` baris 144–149!).
  - `changePassword({required String newPassword})` → `supabase.auth.updateUser(UserAttributes(password: newPassword))`.
- Tambahkan event di `AuthBloc` (mis. `AuthProfileRefreshed`) agar perubahan nama toko langsung memperbarui `AppTopBar` tanpa harus logout-login ulang.
- *(Catatan: kolom `category` usaha di UI Profil belum ada di tabel `stores` — putuskan apakah akan ditambah lewat `alter table public.stores add column business_category text` atau diganti menjadi kolom `phone` yang sudah ada di DB.)*

#### 5.3. Integrasi Push Notification FCM di Flutter (GAP-09)
- Tambahkan `firebase_core`, `firebase_messaging`, dan `flutter_local_notifications` di `mobile/pubspec.yaml`.
- Buat `mobile/lib/core/services/push_notification_service.dart`:
  - Minta izin notifikasi Android 13+ (`requestPermission()`).
  - Ambil FCM token dan `upsert` ke tabel `public.device_tokens` setelah login berhasil.
  - Hapus token perangkat dari `device_tokens` saat logout.
  - Tangani klik notifikasi (`onMessageOpenedApp` & `getInitialMessage`) agar langsung membuka `NotificationsPage` atau `ProductDetailScreens`.

#### 5.4. CRUD Kategori & Supplier (GAP-10)
- Buat repository & dialog/halaman sederhana untuk `public.categories` dan `public.suppliers` (tabel dan RLS-nya sudah siap di `schema.sql`).
- Sambungkan dropdown Supplier di form **Stok Masuk (`stock_in_sheet.dart`)** agar parameter `p_supplier_id` pada RPC `record_stock_in` benar-benar terisi.

#### 5.5. Responsivitas & Routing jika Dijalankan di Web (GAP-11 — Opsional)
- Daftarkan semua tab utama sebagai `StatefulShellRoute` di `mobile/lib/core/router/app_router.dart` (`/dashboard`, `/products`, `/transactions`, `/analytics`, `/notifications`, `/profile`) daripada memakai `Navigator.push` manual di `app_shell.dart`.
- Gunakan `LayoutBuilder`: layar `< 800px` pakai `BottomNavigationBar`, layar `>= 800px` (Web/Desktop) pakai `NavigationRail` / Sidebar kiri dan batasi lebar konten utama (`ConstrainedBox(maxWidth: 1200)`).

---

### Tahap 6: QA, CI/CD, dan Sinkronisasi Dokumentasi

#### 6.1. Lengkapi Folder `qa/` (GAP-12)
1. **`qa/test-plan/TEST_PLAN.md`**: Ruang lingkup uji, lingkungan uji (HP/emulator Android, versi API, browser web admin), strategi uji fungsional & nonfungsional (`response time < 5 detik`), kriteria lulus.
2. **`qa/test-cases/TEST_CASES.md`**: Minimal 20–25 kasus uji lengkap (ID, Prasyarat, Langkah, Data Uji, Expected, Actual, Pass/Fail) yang mencakup:
   - Auth Owner & pembatasan akses Web Admin (Owner ditolak di Web Admin).
   - Transaksi penjualan, stok masuk, stok tidak cukup (ditolak), idempotensi/konkurensi.
   - Forecast: data cukup, data `< 28 hari` (`insufficient_data`), stok `0` (`out_of_stock`), ML service mati (error ramah, tidak crash).
   - Alert: trigger alert, deduplikasi (tidak spam), konfirmasi restock.
   - Nonfungsional: pengukuran waktu respons `POST /predict` (10x percobaan, catat rata-rata & p95).
3. **`qa/bug-log/BUG_LOG.md`**: Catat semua bug yang ditemukan saat pengujian beserta status perbaikannya (`Open`, `Resolved`, `Closed`).

#### 6.2. Tambahkan CI/CD Dasar di `.github/workflows/ci.yml`
- Job 1 (`ml-test`): jalankan `pytest` pada `ml-service/tests/`.
- Job 2 (`mobile-test`): jalankan `flutter analyze` dan `flutter test` pada `mobile/`.
- Job 3 (`web-admin-build`): jalankan `npm run lint` dan `npm run build` pada `web-admin/`.

#### 6.3. Sinkronkan Dokumentasi (GAP-13)
- Perbarui `README.md`:
  - Perbaiki bagian **Arsitektur & Teknologi** agar mencerminkan arsitektur final yang dipilih (mis. Supabase + FastAPI + Web Admin).
  - Perbaiki baris dataset (jelaskan dengan jujur dataset yang digunakan dan keterbatasannya sesuai `PRD.md` baris 232).
  - Tambahkan panduan setup lengkap menjalankan seluruh layanan (`mobile/`, `ml-service/`, `web-admin/`, migrasi Supabase).
- Perbarui diagram UML di `docs/uml/` bila arsitektur final adalah Opsi A (Hybrid Supabase + FastAPI).
- Simpan dokumentasi OpenAPI FastAPI di `docs/api/` dan isi logbook mingguan di `docs/logbook/`.

---

## 7. Pembagian Tugas Tim & Checklist Selesai (DoD)

Mengacu pada struktur tim di `README.md` dan `docs/BACKLOG.md`:

| Anggota | Peran | Fokus Pengerjaan |
|---|---|---|
| **Farrel Andika Chandra** | ML Engineer & Arsitek Backend | Tahap 1 (SQL Admin RLS/RPC), Tahap 2 (FastAPI + `load_model()` + perkecil `.pkl` + Docker), Tahap 3 (Scheduler & worker FCM) |
| **Abdul Muid** | Pengembang Utama (Flutter & Frontend) | Tahap 4 (Web Panel Admin — bisa kolaborasi dengan Farrel), Tahap 5 (Pusat Notifikasi, simpan Profil/Toko ke Supabase, FCM di Flutter, CRUD Kategori/Supplier) |
| **Muhammad Christiano Olyvian Barini** | Ketua Tim & QA | Tahap 6.1 & 6.2 (`test-plan`, eksekusi 20+ `test-cases`, uji performa `< 5 detik`, `bug-log`, CI GitHub Actions) |
| **Abelas Solihin** | Sekretaris & Dokumentator | Tahap 6.3 (Sinkronisasi `README.md`, pembaruan UML, ekspor `docs/api/`, logbook mingguan, bagian batasan dataset & lisensi) |

### Checklist Definition of Done (DoD) Akhir
- [ ] Akun `ADMIN` bisa login ke Web Admin, sedangkan akun `OWNER` ditolak.
- [ ] `GET /health`, `POST /predict`, dan `POST /train` pada FastAPI berjalan dengan waktu respons `< 5 detik` dan lulus unit test.
- [ ] Transaksi baru di Flutter tersimpan di Supabase, stok terpotong atomik, dan jadwal harian memperbarui forecast + mengirim push notification tanpa duplikasi.
- [ ] Edit Profil, Info Toko, Preferensi Notifikasi, dan Ganti Kata Sandi di Flutter benar-benar tersimpan di database setelah restart aplikasi.
- [ ] Tombol lonceng notifikasi menampilkan daftar alert dan mendukung konfirmasi restock.
- [ ] Minimal 20 test case dijalankan dengan bukti Pass/Fail aktual, hasil benchmark API terdokumentasi, dan tidak ada secret/API key yang ter-commit ke Git.
