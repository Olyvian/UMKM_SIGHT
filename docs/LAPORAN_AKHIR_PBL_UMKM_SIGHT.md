<!--Dokumen Laporan Akhir Project Based Learning (PBL) — Disesuaikan dengan Template Laporan Akhir PBL Jurusan Teknologi Informasi Politeknik Negeri Malang-->

<div align="center">

# LAPORAN AKHIR

## PROJECT BASED LEARNING (PBL)

<br>

### **UMKM SIGHT: SISTEM PREDIKSI DAN ANALISIS STOK UMKM BERBASIS APLIKASI MOBILE DENGAN *TIME SERIES FORECASTING***

<br>

*[Logo Politeknik Negeri Malang]*

<br>

**Disusun Oleh:**

| No. | Nama Mahasiswa | NIM |
| :---: | :--- | :---: |
| 1 | Muhammad Christiano Olyvian Barini | 244107020169 |
| 2 | Abdul Muid | 244107020006 |
| 3 | Farrel Andika Chandra | 244107020168 |
| 4 | Abelas Solihin | 244107020052 |

<br>

**JURUSAN TEKNOLOGI INFORMASI**  
**PROGRAM STUDI D4 TEKNIK INFORMATIKA**  
**POLITEKNIK NEGERI MALANG**  
**2026**

</div>

---

## LEMBAR PENGESAHAN

**Judul Proyek PBL:**  
UMKM Sight: Sistem Prediksi dan Analisis Stok UMKM Berbasis Aplikasi Mobile dengan *Time Series Forecasting*

**Mata Kuliah Terintegrasi (Semester 5):**  
1. Pemrograman Mobile  
2. Pembelajaran Mesin  
3. Penjaminan Mutu Perangkat Lunak  

**Disusun Oleh:**
1. Muhammad Christiano Olyvian Barini (NIM. 244107020169)  
2. Abdul Muid (NIM. 244107020006)  
3. Farrel Andika Chandra (NIM. 244107020168)  
4. Abelas Solihin (NIM. 244107020052)  

**Tanggal Diseminasikan:** `[Diisi tanggal diseminasi/sidang PBL]`

| Penguji | Mata Kuliah | Tanda Tangan |
| :--- | :--- | :--- |
| **Penguji 1**<br>`[Diisi Nama Dosen Penguji 1]`<br>NIP. `[Diisi NIP]` | Pemrograman Mobile | .................................... |
| **Penguji 2**<br>`[Diisi Nama Dosen Penguji 2]`<br>NIP. `[Diisi NIP]` | Pembelajaran Mesin | .................................... |
| **Penguji 3**<br>`[Diisi Nama Dosen Penguji 3]`<br>NIP. `[Diisi NIP]` | Penjaminan Mutu Perangkat Lunak | .................................... |

<br>

Mengetahui,

| Ketua Jurusan Teknologi Informasi | Ketua Program Studi D4 Teknik Informatika |
| :--- | :--- |
| <br><br><br> | <br><br><br> |
| **Mungki Astiningrum, S.T., M.Kom.** | **Ely Setyo Astuti, ST., MT.** |
| NIP. 197710302005012001 | NIP. 19760515 200912 2 001 |

---

## DAFTAR GAMBAR

- **Gambar 1** — Antarmuka *Onboarding*, Login, dan Registrasi Aplikasi Mobile *UMKM Sight* (`docs/screenshots/gambar1_mobile_auth.png`)
- **Gambar 2** — Antarmuka *Dashboard*, Katalog Produk, dan Pencatatan Transaksi Aplikasi Mobile *UMKM Sight* (`docs/screenshots/gambar2_mobile_operasional.png`)
- **Gambar 3** — Antarmuka Halaman Analitik Prediksi Kebutuhan Stok (*Forecast*) dan Pusat Notifikasi (`docs/screenshots/gambar3_mobile_analitik_notifikasi.png`)
- **Gambar 4** — Antarmuka Website Panel Admin *UMKM Sight* (`/dasbor`, `/pengguna`, `/model`, `/notifikasi`) (`docs/screenshots/gambar4_web_admin.png`)
- **Gambar 5** — Diagram *Use Case* Sistem *UMKM Sight* (`docs/uml/img/01-use-case.png`)
- **Gambar 6** — Diagram Aktivitas Autentikasi dan Pencatatan Transaksi (`docs/uml/img/04-1-activity-login.png` dan `docs/uml/img/04-2-activity-catat-transaksi.png`)
- **Gambar 7** — Diagram Aktivitas Prediksi Stok, Konfirmasi Restock, Notifikasi Otomatis, dan Pipeline ML (`docs/uml/img/04-3-activity-lihat-prediksi.png` s.d. `docs/uml/img/04-6-activity-pipeline-ml.png`)

---

## DAFTAR TABEL

- **Tabel 1** — Pemangku Kepentingan (*Stakeholders*)
- **Tabel 2** — Jadwal Proyek (Rencana 16 Minggu vs. Realisasi Repositori)
- **Tabel 3** — Pembagian Tugas Anggota Tim
- **Tabel 4** — Teknologi yang Digunakan
- **Tabel 5** — Tantangan dan Solusi Selama Pelaksanaan Proyek
- **Tabel 6** — Panduan Pengguna Utama (Pemilik UMKM — Aplikasi Mobile)
- **Tabel 7** — Panduan Administrator (Pengelola Platform — Website Panel Admin)
- **Tabel 8** — Rekapitulasi Skenario Pengujian dan Hasil Eksekusi QA

---

## DAFTAR ISI

- [LEMBAR PENGESAHAN](#lembar-pengesahan)
- [DAFTAR GAMBAR](#daftar-gambar)
- [DAFTAR TABEL](#daftar-tabel)
- [DAFTAR ISI](#daftar-isi)
- [RINGKASAN EKSEKUTIF](#ringkasan-eksekutif)
- [BAB I PENDAHULUAN](#bab-i-pendahuluan)
  - [1.1. Latar Belakang](#11-latar-belakang)
  - [1.2. Rumusan Masalah](#12-rumusan-masalah)
  - [1.3. Tujuan Proyek](#13-tujuan-proyek)
  - [1.4. Ruang Lingkup Proyek](#14-ruang-lingkup-proyek)
- [BAB II PROJECT CHARTER](#bab-ii-project-charter)
  - [2.1. Deskripsi Proyek](#21-deskripsi-proyek)
  - [2.2. Tujuan dan Sasaran](#22-tujuan-dan-sasaran)
  - [2.3. Ruang Lingkup](#23-ruang-lingkup)
  - [2.4. Pemangku Kepentingan](#24-pemangku-kepentingan)
  - [2.5. *Success Criteria*](#25-success-criteria)
- [BAB III SPESIFIKASI KEBUTUHAN PERANGKAT LUNAK (SKPL)](#bab-iii-spesifikasi-kebutuhan-perangkat-lunak-skpl)
  - [3.1. Kebutuhan Fungsional](#31-kebutuhan-fungsional)
  - [3.2. Kebutuhan Non-Fungsional](#32-kebutuhan-non-fungsional)
  - [3.3. *Use Case* Diagram](#33-use-case-diagram)
- [BAB IV PERENCANAAN PROYEK](#bab-iv-perencanaan-proyek)
  - [4.1. Jadwal Proyek](#41-jadwal-proyek)
  - [4.2. Pembagian Tugas](#42-pembagian-tugas)
- [BAB V IMPLEMENTASI PROYEK](#bab-v-implementasi-proyek)
  - [5.1. Langkah – langkah Pelaksanaan](#51-langkah--langkah-pelaksanaan)
  - [5.2. Teknologi atau Metode yang Digunakan](#52-teknologi-atau-metode-yang-digunakan)
  - [5.3. Tantangan dan Solusi](#53-tantangan-dan-solusi)
- [BAB VI IMPLEMENTASI PROYEK (PENGUJIAN & EVALUASI)](#bab-vi-implementasi-proyek-pengujian--evaluasi)
  - [6.1. Metode Pengujian](#61-metode-pengujian)
  - [6.2. Hasil Pengujian](#62-hasil-pengujian)
  - [6.3. Evaluasi Terhadap Spesifikasi](#63-evaluasi-terhadap-spesifikasi)
- [BAB VII IMPLEMENTASI PROYEK (PANDUAN PENGGUNAAN & PEMECAHAN MASALAH)](#bab-vii-implementasi-proyek-panduan-penggunaan--pemecahan-masalah)
  - [7.1. Cara Penggunaan](#71-cara-penggunaan)
  - [7.2. Pemecahan Masalah](#72-pemecahan-masalah)
- [BAB VIII KESIMPULAN](#bab-viii-kesimpulan)
  - [8.1. Kesimpulan Tentang Keberhasilan Proyek](#81-kesimpulan-tentang-keberhasilan-proyek)
  - [8.2. Rekomendasi Untuk Pengembangan Lebih Lanjut](#82-rekomendasi-untuk-pengembangan-lebih-lanjut)
- [BAB IX DAFTAR PUSTAKA / DAFTAR REFERENSI](#bab-ix-daftar-pustaka--daftar-referensi)

---

## RINGKASAN EKSEKUTIF

Usaha Mikro, Kecil, dan Menengah (UMKM) ritel—khususnya toko kelontong dan sembako—masih sering mengelola stok barang secara manual berdasarkan perkiraan subjektif. Kondisi tersebut menimbulkan dua risiko operasional utama: kehabisan stok (*stockout*) pada barang yang diminati pelanggan sehingga toko kehilangan potensi penjualan, serta kelebihan stok (*overstock*) yang membekukan modal usaha dan meningkatkan risiko kerusakan atau kedaluwarsa barang.

Proyek *Project Based Learning* (PBL) **UMKM Sight** dikembangkan oleh tim mahasiswa D4 Teknik Informatika Politeknik Negeri Malang sebagai integrasi tiga mata kuliah Semester 5, yaitu **Pemrograman Mobile**, **Pembelajaran Mesin**, dan **Penjaminan Mutu Perangkat Lunak**. Sistem ini dirancang untuk memfasilitasi pencatatan transaksi penjualan serta pergerakan stok secara terstruktur di aplikasi *mobile*, sekaligus menyediakan prediksi permintaan harian (*time series forecasting*) dan estimasi jumlah hari hingga stok habis (*days until stockout*) beserta rekomendasi *restock* dan peringatan otomatis.

Dari sisi arsitektur perangkat lunak, sistem diimplementasikan dengan pendekatan *hybrid*:
1. **Aplikasi Mobile (Flutter):** Mendukung autentikasi email dan *Google Sign-In*, manajemen katalog produk, kategori, dan pemasok, pencatatan transaksi penjualan (`SALE`), stok masuk (`STOCK_IN`), dan koreksi stok (`ADJUSTMENT`) melalui RPC atomik database, ringkasan *dashboard*, analitik prediksi stok, serta pusat notifikasi terintegrasi *Firebase Cloud Messaging* (FCM).
2. **Backend Data & Orkestrasi (Supabase):** Menggunakan *PostgreSQL* dengan *Row Level Security* (RLS), *trigger* otomatis untuk peringatan stok menipis (`LOW_STOCK`), RPC atomik (`record_sale`, `record_stock_in`, `adjust_stock`), serta *Supabase Edge Function* (`daily-forecast-notify`) untuk sinkronisasi prediksi harian dan pengiriman notifikasi `RESTOCK_ALERT`.
3. **Layanan Machine Learning (`ml-service`, FastAPI):** Menjalankan *pipeline* evaluasi multi-model (*Naive*, *Moving Average*, *Seasonal Naive*, *SARIMA*, dan *SARIMA with Trend*) dengan keluaran prediksi 7 hari, interval kepercayaan 80%, dan estimasi *stockout*. Layanan ini dikemas menggunakan Docker dan dideploy ke *Azure Container Apps*.
4. **Website Panel Admin (`web-admin`, Next.js 15):** Menyediakan dasbor pemantauan bagi peran `ADMIN`, pengelolaan akun pemilik UMKM (`admin_set_role`, `admin_set_active`) beserta pencatatan *audit log*, pemantauan performa model ML, pemantauan notifikasi, serta ekspor CSV.

Hasil pengujian menunjukkan capaian dan catatan sebagai berikut:
- **Evaluasi Model ML:** Pada horizon 7 hari menggunakan dataset sintetis 20 produk sembako (`retail_sales_ml_apl.csv`), *pipeline* mencapai **WAPE median 12,8%**, **MAPE median 14,0%**, dan **MAE 1,98** dengan `20/20` produk memiliki WAPE `<= 20%`. Uji validasi silang pada dataset eksternal nyata (*Kaggle Store Item Demand*) mencatat **WAPE median 20,6%**.
- **Pengujian Fungsional & Integrasi Mobile (Maestro + Supabase):** Dari **25 Skenario Uji (`TS-001`–`TS-025`)** yang terdiri atas **93 Test Case aktif**, sebanyak **22 Test Case** pada modul notifikasi dan FCM (`TS-016`–`TS-018`) telah dieksekusi dengan hasil **17 Pass**, **1 Fail** (`TC-053` / `DEF-001` berstatus *Major* terkait duplikasi notifikasi `LOW_STOCK` pada *trigger* database), dan **4 Blocked** (`TC-064` ketiadaan akun uji nol notifikasi, serta `TC-068`–`TC-070` karena *secret* FCM pada *Edge Function* belum dikonfigurasi). Sebanyak **71 Test Case** lainnya (`TS-001`–`TS-015` dan `TS-019`–`TS-025`) masih berstatus *Not Run* di lembar pelacakan QA.
- **Unit & Widget Test:** Modul `web-admin` lulus `7/7` pengujian (*Vitest*); `ml-service` lulus `42/44` unit test pada lingkungan Python lokal (`2` kasus SARIMA gagal karena paket `statsmodels` belum terpasang di lingkungan uji lokal dan `test_api.py` memerlukan `httpx`); sedangkan pada `mobile`, `35` widget test lulus dan `8` test gagal akibat perubahan komponen UI pasca redesain antarmuka (`feat/ui-redesign`).

Secara keseluruhan, seluruh komponen inti UMKM Sight telah terintegrasi dari hulu (aplikasi mobile dan basis data) ke hilir (layanan ML *cloud* dan panel admin), namun penyelesaian *defect* deduplikasi notifikasi (`DEF-001`), konfigurasi *secret* FCM di *Edge Function*, pembaruan *widget test* yang tertinggal pasca redesain, serta penuntasan sisa 71 *test case* fungsional/performa masih diperlukan sebelum aplikasi siap dirilis penuh ke produksi.

---

## BAB I PENDAHULUAN

### 1.1. Latar Belakang

Usaha Mikro, Kecil, dan Menengah (UMKM) merupakan tulang punggung perekonomian Indonesia, dengan sektor ritel dan perdagangan kebutuhan pokok menyumbang porsi operasional harian yang tinggi. Meski demikian, sebagian besar pelaku UMKM masih menjalankan manajemen inventori secara konvensional, misalnya mencatat penjualan di buku tulis atau hanya mengandalkan pengamatan visual terhadap rak barang.

Pola pengelolaan inventori yang tidak terukur menimbulkan permasalahan berulang:
1. **Kesulitan memprediksi kebutuhan stok mendatang:** Pemilik toko tidak mengetahui secara pasti rata-rata laju permintaan harian maupun pola musiman mingguan tiap produk, sehingga keputusan *restock* lebih sering bersifat reaktif.
2. **Risiko *stockout* dan *overstock*:** Ketika produk laris kehabisan stok mendadak, toko kehilangan pendapatan dan kepercayaan pelanggan. Sebaliknya, pembelian berlebih tanpa dasar data permintaan mengikat modal kerja dan berisiko menimbulkan penyusutan atau kedaluwarsa barang.
3. **Ketiadaan peringatan dini yang terukur:** Tanpa penghitungan *days until stockout* yang mempertimbangkan tenggat pengiriman pemasok (*lead time*), pemilik UMKM kerap terlambat memesan ulang barang.
4. **Kesenjangan akses terhadap teknologi analitik:** Banyak sistem ERP atau perangkat lunak manajemen ritel berukuran besar, kompleks, berbiaya tinggi, dan belum menyediakan peramalan permintaan (*time series forecasting*) yang ramah bagi pelaku usaha mikro di perangkat *smartphone*.

Berangkat dari permasalahan tersebut, proyek PBL Semester 5 **UMKM Sight** dibangun untuk menghadirkan solusi terpadu bagi pemilik UMKM dalam mencatat transaksi harian, memantau mutasi stok secara akurat, memperoleh prediksi kebutuhan barang 7 hari ke depan berbasis *time series forecasting*, serta menerima peringatan dini otomatis sebelum stok benar-benar habis.

### 1.2. Rumusan Masalah

Berdasarkan latar belakang di atas, rumusan masalah dalam proyek PBL ini adalah sebagai berikut:
1. Bagaimana merancang dan membangun aplikasi *mobile* berbasis Flutter yang mudah digunakan pelaku UMKM untuk mengelola katalog produk, mencatat penjualan, mencatat stok masuk, dan memantau riwayat mutasi stok secara atomik dan aman?
2. Bagaimana membangun layanan *Machine Learning* berbasis *time series forecasting* yang mampu memprediksi kebutuhan stok produk harian, menghitung perkiraan hari hingga stok habis (*days until stockout*), serta menangani kasus produk dengan riwayat penjualan yang belum mencukupi (`< 28` hari)?
3. Bagaimana mengintegrasikan mekanisme deteksi dini dan peringatan otomatis (baik di pusat notifikasi aplikasi maupun *push notification* Android) agar pemilik UMKM segera mendapatkan notifikasi saat stok menipis atau diprediksi habis?
4. Bagaimana menyediakan Website Panel Admin untuk memantau pengguna, toko, performa model *Machine Learning*, serta riwayat notifikasi, sekaligus memvalidasi kualitas sistem melalui perencanaan dan eksekusi pengujian perangkat lunak yang terukur?

### 1.3. Tujuan Proyek

Tujuan pelaksanaan proyek PBL **UMKM Sight** adalah:
1. Menghasilkan aplikasi *mobile* Android (`mobile/`) dengan antarmuka modern yang mendukung pencatatan transaksi penjualan, stok masuk, penyesuaian stok, manajemen produk/kategori/pemasok, dan pemantauan kondisi stok toko.
2. Mengimplementasikan layanan API prediksi stok (`ml-service/`) menggunakan FastAPI yang mengevaluasi beberapa model *time series* (*Naive*, *Moving Average*, *Seasonal Naive*, *SARIMA*, *SARIMA with Trend*) untuk menghasilkan prediksi permintaan 7 hari beserta interval kepercayaan 80% dan rekomendasi *restock*.
3. Membangun arsitektur backend basis data di Supabase dengan aturan isolasi data per pemilik toko (*Row Level Security*), fungsi RPC atomik untuk mutasi stok, *trigger* notifikasi otomatis, serta penjadwal harian (*Edge Function*).
4. Mengembangkan Website Panel Admin (`web-admin/`) berbasis Next.js untuk pengelolaan peran/status pengguna beserta *audit log*, pemantauan toko, pemantauan model ML dan pemicuan pelatihan ulang (*retrain*), serta ekspor log notifikasi.
5. Menyusun dokumen skenario pengujian, menjalankan pengujian terotomasi dan manual (Maestro, Vitest, Pytest, Flutter Test), mendokumentasikan temuan cacat (*defect*), serta mengevaluasi ketercapaian terhadap spesifikasi.

### 1.4. Ruang Lingkup Proyek

Untuk menjaga fokus pengerjaan dalam satu semester, ruang lingkup proyek UMKM Sight dibatasi pada hal-hal berikut:
1. **Peran Pengguna (2 Peran Utama):**
   - **Pemilik UMKM (`OWNER`):** Menggunakan aplikasi *mobile* Android untuk mengelola data toko, kategori, pemasok, produk, transaksi penjualan/stok, melihat grafik prediksi stok, serta menerima dan menindaklanjuti notifikasi *restock*.
   - **Administrator (`ADMIN`):** Menggunakan Website Panel Admin (`web-admin`) untuk memantau ringkasan platform, mengelola status aktif/peran pengguna, memantau toko, memantau/melatih ulang model ML, dan memantau/mengekspor log notifikasi.
2. **Fitur *Machine Learning*:** Prediksi permintaan jangka pendek (*default* horizon 7 hari; didukung opsi rentang 1–30 hari pada API `/predict`) menggunakan model *univariate time series* (`naive`, `moving_average`, `seasonal_naive`, `sarima`, `sarima_trend`) dengan ambang minimum 28 hari riwayat penjualan untuk mencegah angka prediksi yang tidak valid.
3. **Batasan Non-MVP (Di luar cakupan iterasi ini):** Fitur akuntansi keuangan lengkap/perpajakan, *multi-store* terpusat lintas banyak cabang dalam satu akun sekaligus, pemindaian *barcode* fisik dengan perangkat keras eksternal POS/printer struk termal, mode *offline-first* penuh dengan antrean sinkronisasi tulis (*write queue*), serta pelacakan rute kurir pemasok secara *real-time*.

---

## BAB II PROJECT CHARTER

### 2.1. Deskripsi Proyek

**UMKM Sight** adalah sistem manajemen inventori cerdas berbasis aplikasi *mobile*, layanan *cloud database*, dan *microservice Machine Learning* yang ditujukan bagi pelaku UMKM ritel (seperti toko sembako dan kelontong). Sistem mengubah data pencatatan penjualan dan stok harian menjadi informasi prediktif yang dapat ditindaklanjuti: kapan sebuah produk diperkirakan akan habis (*days until stockout*), berapa unit yang disarankan untuk dipesan ulang (*suggested restock quantity*), dan kapan pemilik usaha harus bertindak agar operasional penjualan tidak terhenti.

Pada tahap awal perencanaan (`docs/prd/PRD.md`), backend utama dirancang menggunakan Laravel REST API. Namun, dalam pelaksanaan pengembangan dan penyelarasan kebutuhan *real-time*, autentikasi, serta *deployment* (*docs/GAP.md*), arsitektur berevolusi menjadi arsitektur **Hybrid Cloud**: **Flutter** sebagai klien *mobile*, **Supabase** sebagai lapisan basis data PostgreSQL, autentikasi, kontrol akses RLS, penyimpanan gambar, serta *Edge Functions*, **FastAPI (Python)** sebagai layanan inferensi dan pelatihan model ML yang dideploy ke **Azure Container Apps**, serta **Next.js** sebagai portal Website Panel Admin.

### 2.2. Tujuan dan Sasaran

1. **Digitalisasi Pencatatan Harian UMKM:** Menyediakan alur pencatatan penjualan, barang masuk, dan koreksi stok yang cepat dan atomik sehingga stok tidak pernah bernilai negatif atau korup akibat ketidakkonsistenan perhitungan.
2. **Peramalan Permintaan Berbasis Data:** Mengotomasi pemilihan model *time series* terbaik per SKU berdasarkan metrik error historis (*WAPE*/*MAPE*/*MAE*/*RMSE*) melalui skema evaluasi *train-test split*.
3. **Peringatan Dini Otomatis (*Proactive Alerting*):** Menyampaikan peringatan stok menipis (`LOW_STOCK`), stok habis (`OUT_OF_STOCK`), dan prediksi stok hampir habis (`RESTOCK_ALERT`) melalui pusat notifikasi aplikasi serta dukungan *push notification* Android.
4. **Tata Kelola & Observabilitas Admin:** Memastikan seluruh pengguna, performa model ML, dan aktivitas notifikasi dapat diawasi secara terpusat oleh administrator dengan *audit trail*.

### 2.3. Ruang Lingkup

Ruang lingkup pengiriman sistem mencakup empat artefak perangkat lunak utama dalam repositori `UMKM_SIGHT`:
- `mobile/` — Aplikasi Android Flutter (BLoC state management, GoRouter, integrasi Supabase & Firebase Messaging).
- `ml-service/` — Paket `umkm_ml` dan layanan FastAPI (`/health`, `/models`, `/predict`, `/sync-store/{store_id}`, `/train`), container Docker, serta CI *build image* ke GitHub Container Registry (GHCR).
- `web-admin/` — Aplikasi web administrator Next.js 15 + TypeScript + Tailwind CSS + SQL kebijakan RLS & RPC admin (`admin_policies.sql`, `admin_rpc.sql`).
- `supabase/` & `mobile/supabase/` — Skema PostgreSQL (`schema.sql`), fungsi RPC, *trigger*, *views*, dan *Edge Function* `daily-forecast-notify`.

### 2.4. Pemangku Kepentingan

**Tabel 1 — Pemangku Kepentingan**

| No. | Pemangku Kepentingan | Peran | Kepentingan / Tanggung Jawab Utama |
| :---: | :--- | :--- | :--- |
| 1 | Pemilik Usaha Mikro/Kecil (UMKM Ritel/Sembako) | Pengguna Utama (`OWNER`) | Mencatat produk, penjualan, dan stok masuk melalui aplikasi mobile; menerima rekomendasi restock dan notifikasi stok kritis. |
| 2 | Administrator Platform | Pengelola Sistem (`ADMIN`) | Mengelola akun pengguna dan peran (`OWNER`/`ADMIN`), memantau toko, mengevaluasi/melatih ulang model ML, dan memantau log notifikasi via Website Panel Admin. |
| 3 | Dosen Pembimbing & Penguji PBL (Jurusan TI Polinema) | Evaluator & Penilai Akademik | Memberikan arahan teknis pada mata kuliah Pemrograman Mobile, Pembelajaran Mesin, dan Penjaminan Mutu Perangkat Lunak serta mengevaluasi luaran sistem. |
| 4 | Tim Pengembang PBL UMKM Sight | Pelaksana Proyek | Merancang, mengimplementasikan, mengintegrasikan, menguji, dan mendokumentasikan keseluruhan sistem sesuai target semester 5. |

### 2.5. *Success Criteria*

Keberhasilan proyek diukur menggunakan kriteria berikut (berdasarkan `docs/prd/PRD.md`, `docs/GAP.md`, dan `ml-service/README.md`):
1. **Keberhasilan Fungsional Inti:** Seluruh alur transaksi penjualan, stok masuk, dan koreksi stok berjalan secara atomik di database; pengguna dapat mendaftar/masuk (email maupun Google Sign-In) dan melihat ringkasan stok secara akurat.
2. **Kinerja & Akurasi Model ML:** Model peramalan mencapai target kesalahan prediksi `<= 20%` (WAPE/MAPE) pada data uji produk yang memenuhi syarat riwayat minimal 28 hari, dan produk dengan riwayat di bawah batas minimum ditangani secara aman (`insufficient_data`) tanpa menghasilkan prediksi fiktif.
3. **Kesiapan Integrasi Prediksi & Notifikasi:** Layanan FastAPI `/health`, `/predict`, `/sync-store/{store_id}`, dan `/train` berjalan aktif, serta notifikasi stok menipis tersimpan ke `public.notifications` dan dapat ditindaklanjuti menjadi aksi *restock*.
4. **Keamanan Data:** Kebijakan RLS Supabase memisahkan kepemilikan data antar-toko (`OWNER` hanya melihat tokonya sendiri), sedangkan rute Website Panel Admin menolak akses selain `ADMIN`.
5. **Keterujian & Dokumentasi:** Tersedia rencana uji, skenario dan *test case* terdokumentasi di Google Sheets beserta skrip uji terotomasi, pencatatan *bug log*, dokumentasi OpenAPI (`docs/api/openapi.json`), diagram UML (`docs/uml/`), dan laporan akhir yang mencerminkan kondisi aktual sistem.

---

## BAB III SPESIFIKASI KEBUTUHAN PERANGKAT LUNAK (SKPL)

### 3.1. Kebutuhan Fungsional

Spesifikasi kebutuhan fungsional dirumuskan dalam `FR-01` hingga `FR-13` pada `docs/prd/PRD.md` serta dilengkapi kebutuhan panel admin dan notifikasi otomatis pada implementasi aktual (`docs/GAP.md` dan `docs/uml/src/01-use-case.puml`):

1. **Autentikasi, Profil Pengguna, dan Pengaturan Toko (`FR-01`, `FR-02`, `FR-13`):**
   - Sistem menyediakan halaman *Splash*, *Onboarding*, Login (email/kata sandi serta *Google Sign-In* untuk Android/Web), Registrasi akun pemilik UMKM (otomatis membuat profil di `profiles` dan data toko awal di `stores`), Lupa Kata Sandi, serta *Reset Password* melalui *deep link*.
   - Pemilik UMKM dapat memperbarui nama pengguna, data toko (`store_name`, alamat, nomor telepon, *lead time* default, ambang batas peringatan `alert_threshold_days`), preferensi notifikasi, serta mengubah kata sandi yang tersimpan persisten di Supabase.

![Antarmuka Onboarding, Login, dan Registrasi Aplikasi Mobile UMKM Sight](screenshots/gambar1_mobile_auth.png)  
*Gambar 1 — Tampilan Antarmuka Onboarding, Login, dan Registrasi Aplikasi Mobile UMKM Sight (`docs/screenshots/gambar1_mobile_auth.png`)*

2. **Dashboard Ringkasan Toko (`FR-03`):**
   - Aplikasi menampilkan ringkasan kondisi toko: total produk aktif, jumlah produk berstatus stok kritis/habis, ringkasan penjualan harian, serta *badge* jumlah notifikasi belum dibaca di ikon lonceng pada *AppTopBar*.

3. **Manajemen Produk, Kategori, dan Pemasok (`FR-04`):**
   - Pemilik UMKM dapat melihat daftar produk, melakukan pencarian/filter kategori, menambah produk baru (`stock_code`, nama, kategori, pemasok, harga jual, harga beli, satuan, stok awal, `min_stock`, `lead_time_days`), mengubah data produk, mengunggah foto produk (maks. 5 MB), serta mengarsipkan produk (`is_active = false`).
   - Tersedia fitur CRUD Kategori (`CategoryManagerSheet`) dan Pemasok (`SupplierOption`) untuk melengkapi metadata produk dan stok masuk.

4. **Pencatatan Penjualan, Stok Masuk, Koreksi Stok, dan Mutasi (`FR-05`, `FR-06`, `FR-07`, `FR-08`):**
   - **Catat Penjualan (`record_sale` RPC):** Pemilik dapat memilih satu atau beberapa produk beserta kuantitasnya; sistem memvalidasi ketersediaan stok, memotong `current_stock` secara atomik, menyimpan baris pada `transactions`, `transaction_items`, dan `stock_movements` (`SALE`).
   - **Catat Stok Masuk (`record_stock_in` RPC):** Menambah stok produk (dapat memilih pemasok dan catatan) serta mencatat mutasi `STOCK_IN`.
   - **Koreksi Stok (`adjust_stock` RPC):** Menyesuaikan stok aktual dengan alasan wajib dan mencatat mutasi `ADJUSTMENT`.
   - **Riwayat Transaksi:** Menampilkan daftar transaksi penjualan, filter tanggal, dan rincian item transaksi.

![Antarmuka Dashboard, Katalog Produk, dan Transaksi Aplikasi Mobile UMKM Sight](screenshots/gambar2_mobile_operasional.png)  
*Gambar 2 — Tampilan Antarmuka Dashboard, Katalog Produk, dan Pencatatan Transaksi Aplikasi Mobile UMKM Sight (`docs/screenshots/gambar2_mobile_operasional.png`)*

5. **Prediksi Permintaan & Analisis *Stockout* (`FR-09`, `FR-10`, `FR-11`):**
   - Layanan ML menghitung prediksi permintaan harian (`horizon_days`, default 7 hari) beserta batas bawah dan batas atas interval kepercayaan 80% (`lower_bound`, `upper_bound`) dan metrik akurasi (`MAE`, `RMSE`, `MAPE`, `WAPE`).
   - Sistem menghitung estimasi hari menuju habis (`days_until_stockout`), status stok (`out_of_stock`, `will_run_out`, `sufficient`, `no_forecast`), serta saran jumlah pengadaan ulang (`suggested_restock_qty`).
   - Produk dengan riwayat penjualan valid kurang dari 28 hari menampilkan status `insufficient_data` disertai pesan informatif.

6. **Pusat Notifikasi & Peringatan Otomatis (`FR-12` dan perluasan `GAP-07`–`GAP-09`):**
   - *Trigger* database `public._notify_stock()` secara otomatis membuat notifikasi `LOW_STOCK` atau `OUT_OF_STOCK` saat stok menyentuh/di bawah `min_stock` atau bernilai `0` (jika preferensi toko aktif).
   - *Edge Function* `daily-forecast-notify` memanggil sinkronisasi prediksi (`/sync-store/{store_id}`), memeriksa kandidat dari RPC `restock_alert_candidates`, melakukan deduplikasi 24 jam, menyisipkan notifikasi `RESTOCK_ALERT`, dan mengirim *push notification* ke token perangkat pada `device_tokens` melalui FCM HTTP v1 API.
   - Halaman Pusat Notifikasi (`NotificationsPage`) menampilkan daftar notifikasi, filter "Belum Dibaca", aksi tandai dibaca (satuan maupun semua), serta tombol **Catat Restock** yang membuka dialog stok masuk dan otomatis menandai notifikasi terkait sudah dibaca.

![Antarmuka Analitik Prediksi Stok dan Pusat Notifikasi Aplikasi Mobile UMKM Sight](screenshots/gambar3_mobile_analitik_notifikasi.png)  
*Gambar 3 — Tampilan Antarmuka Halaman Analitik Prediksi Stok dan Pusat Notifikasi Aplikasi Mobile UMKM Sight (`docs/screenshots/gambar3_mobile_analitik_notifikasi.png`)*

7. **Website Panel Admin (`UC20`–`UC23`):**
   - Rute terproteksi bagi akun dengan `profiles.role === 'ADMIN'`: `/login`, `/dasbor`, `/pengguna`, `/toko`, `/model`, `/notifikasi` (+ `/notifikasi/export` untuk unduhan CSV), `/pengaturan`, `/akses-ditolak`, dan `/keluar`.
   - Admin dapat mengaktifkan/menonaktifkan akun pengguna (`admin_set_active`), mengubah peran (`admin_set_role`), memicu pelatihan ulang model ML (`POST /train` dilindungi `X-Admin-Api-Key`), mengaktifkan model ML (`admin_activate_ml_model`), serta memantau catatan aksi di tabel `admin_audit_log`.

![Antarmuka Website Panel Admin UMKM Sight](screenshots/gambar4_web_admin.png)  
*Gambar 4 — Tampilan Antarmuka Website Panel Admin UMKM Sight: Dasbor, Kelola Pengguna, Model & Forecast, serta Log Notifikasi (`docs/screenshots/gambar4_web_admin.png`)*

### 3.2. Kebutuhan Non-Fungsional

1. **Keamanan:**
   - Autentikasi berbasis token JWT Supabase Auth; seluruh tabel bisnis menerapkan *Row Level Security* (RLS) sehingga pemilik UMKM hanya dapat mengakses data toko miliknya sendiri (`user_id = auth.uid()`).
   - Fungsi tulis administratif (`admin_set_role`, `admin_set_active`, `admin_activate_ml_model`) menggunakan `SECURITY DEFINER` dengan validasi `public.is_admin()` dan pencatatan ke `admin_audit_log`; admin dilarang menurunkan peran atau menonaktifkan akunnya sendiri.
   - Endpoint sensitif FastAPI (`/sync-store/{store_id}` dan `/train`) dilindungi header `X-Admin-Api-Key`; *Edge Function* `daily-forecast-notify` memvalidasi `x-job-secret` (`DAILY_NOTIFY_SECRET`) atau JWT `ADMIN`.
   - Kredensial sensitif (`SUPABASE_SERVICE_ROLE_KEY`, `ML_ADMIN_API_KEY`, kunci akun layanan Firebase) disimpan sebagai *environment variable* / *secret* server dan tidak di-*commit* ke repositori Git.
2. **Kinerja dan Ketersediaan:**
   - Endpoint inferensi `POST /predict` menggunakan pemuatan model ter-*cache* di memori/disk (`registry.py`) tanpa melatih ulang dari nol pada setiap permintaan, dengan target waktu respons `< 5 detik`.
   - Layanan ML di-*host* pada kontainer cloud (*Azure Container Apps*) yang dapat diakses aplikasi mobile maupun *Edge Function*, serta aplikasi mobile menangani kegagalan koneksi layanan prediksi secara aman tanpa *crash*.
3. **Kemudahan Penggunaan dan Kompatibilitas:**
   - Aplikasi *mobile* dirancang untuk perangkat Android (target SDK sesuai konfigurasi Flutter Android; telah diuji pada Android 11 emulator dan perangkat fisik Android 16) termasuk tampilan layar sempit `360dp`.
   - Bahasa antarmuka menggunakan Bahasa Indonesia yang ringkas dan familier bagi pelaku UMKM ritel.
   - Integritas transaksi dijaga melalui RPC atomik di PostgreSQL (`record_sale`, `record_stock_in`, `adjust_stock`) agar mutasi stok dan catatan transaksi selalu konsisten.

### 3.3. *Use Case* Diagram

Sistem melibatkan **5 aktor** (`Pemilik UMKM`, `Admin`, `Layanan ML`, `FCM`, dan `Penjadwal`) serta **23 Use Case (`UC01`–`UC23`)** yang terdokumentasi pada `docs/uml/src/01-use-case.puml` dan dirender ke gambar berikut.

![Diagram Use Case Sistem UMKM Sight](uml/img/01-use-case.png)
*Gambar 5 — Diagram Use Case Sistem UMKM Sight (`docs/uml/img/01-use-case.png`)*

Untuk alur proses rinci, repositori juga dilengkapi enam diagram aktivitas (*Activity Diagram*) yang tersedia pada folder `docs/uml/img/`:
- [04-1-activity-login.png](uml/img/04-1-activity-login.png) — Alur Login & Verifikasi Peran
- [04-2-activity-catat-transaksi.png](uml/img/04-2-activity-catat-transaksi.png) — Alur Catat Transaksi & Mutasi Stok
- [04-3-activity-lihat-prediksi.png](uml/img/04-3-activity-lihat-prediksi.png) — Alur Melihat Prediksi Kebutuhan Stok
- [04-4-activity-konfirmasi-restock.png](uml/img/04-4-activity-konfirmasi-restock.png) — Alur Konfirmasi *Restock* dari Notifikasi
- [04-5-activity-notifikasi-otomatis.png](uml/img/04-5-activity-notifikasi-otomatis.png) — Alur Penjadwal Harian & *Push Notification* Otomatis
- [04-6-activity-pipeline-ml.png](uml/img/04-6-activity-pipeline-ml.png) — Alur *Pipeline* Evaluasi & Pelatihan *Machine Learning*

---

## BAB IV PERENCANAAN PROYEK

### 4.1. Jadwal Proyek

Pada dokumen perencanaan awal (`docs/prd/PRD.md`), proyek direncanakan dalam rentang 16 minggu dengan 4 *checkpoint* (`CP-1` s.d. `CP-4`). Dalam realisasi aktual berdasarkan riwayat *commit* Git (`12 Oktober 2026` s.d. `14 Desember 2026`), pengerjaan dipadatkan ke dalam fase-fase eksekusi berikut:

**Tabel 2 — Jadwal Proyek (Rencana PRD vs. Realisasi Repositori)**

| Fase / Checkpoint | Rencana PRD (16 Minggu) | Realisasi pada Repositori (`git log`) | Luaran Utama |
| :--- | :--- | :--- | :--- |
| **Fase 1 (`CP-1`)**<br>Inisiasi, PRD & Desain | Minggu 1–3: Studi kasus, PRD, arsitektur, desain basis data & UML | 12 Okt – 18 Okt 2026 | `README.md`, `docs/prd/PRD.md`, diagram UML (`docs/uml/`) |
| **Fase 2 (`CP-2`)**<br>Fondasi Mobile, DB & Pipeline ML | Minggu 4–8: Autentikasi, CRUD produk/transaksi, eksperimen model time-series | 19 Okt – 15 Nov 2026 | Scaffolding Flutter (`mobile/`), skema SQL Supabase (`schema.sql`), paket `umkm_ml` (`ml-service/`) & dataset pelatihan |
| **Fase 3 (`CP-3`)**<br>Integrasi Hybrid Cloud & Gap Remediation | Minggu 9–12: Integrasi penuh backend–mobile–ML, panel admin & notifikasi | 16 Nov – 9 Des 2026 | Sinkronisasi Supabase, FastAPI ML Service + Docker + Azure Container Apps, `web-admin` Next.js 15, `daily-forecast-notify`, FCM push & `NotificationsPage` |
| **Fase 4 (`CP-4`)**<br>Redesain UI, QA & Dokumentasi Akhir | Minggu 13–16: Pengujian sistem, perbaikan bug, dokumentasi API & laporan | 10 Des – 14 Des 2026 *(masih berjalan untuk penutupan sisa QA)* | Redesain UI (`feat/ui-redesign`), Google Sign-In, CRUD kategori, OpenAPI spec (`docs/api/openapi.json`), skrip Maestro (`qa/maestro/`), dan Laporan Akhir |

### 4.2. Pembagian Tugas

Pembagian peran dan tanggung jawab akhir tim mengacu pada `README.md` serta kontribusi riil pada repositori Git:

**Tabel 3 — Pembagian Tugas Anggota Tim**

| No. | Nama Anggota (NIM) | Peran Utama | Tanggung Jawab & Kontribusi Kunci |
| :---: | :--- | :--- | :--- |
| 1 | **Muhammad Christiano Olyvian Barini**<br>(244107020169) | Ketua Tim & QA / Penguji | Koordinasi tim lintas mata kuliah, penyusunan skenario/kasus uji pada Google Sheet (`TS-001`–`TS-025`), implementasi subflow & 22 skrip otomasi Maestro (`qa/maestro/tc049`–`tc071`), eksekusi uji pada emulator & perangkat fisik Android, pencatatan defect (`DEF-001`), serta kontribusi integrasi halaman notifikasi mobile. |
| 2 | **Abdul Muid**<br>(244107020006) | ML Engineer & Arsitek Sistem (Backend) | Perancangan skema PostgreSQL/RLS/RPC Supabase, pengembangan *pipeline* `umkm_ml` & FastAPI `ml-service`, containerisasi Docker & CI GHCR ke Azure Container Apps, pembangunan Website Panel Admin (`web-admin`), *Edge Function* `daily-forecast-notify`, CRUD kategori, dan *Google Sign-In*. |
| 3 | **Farrel Andika Chandra**<br>(244107020168) | Pengembang Utama (Mobile App Flutter) | Pengembangan modul fitur Flutter (`dashboard`, `products`, `analytics`, `auth`), implementasi *repository* dan *widget* pencatatan penjualan, stok masuk, koreksi stok, tampilan analitik prediksi, serta integrasi alur notifikasi stok di aplikasi mobile. |
| 4 | **Abelas Solihin**<br>(244107020052) | Sekretaris & Dokumentator | Penyusunan dan pembaruan dokumen desain/auth UI (`login`, `register`, komponen form), sinkronisasi dokumentasi proyek (`README.md`, diagram UML, dokumentasi alur sistem), serta pengelolaan administrasi laporan proyek. |

*(Catatan konsistensi: Dokumen `docs/BACKLOG.md` dan `docs/GAP.md` versi awal sempat mencatat pertukaran posisi peran antara Abdul Muid dan Farrel Andika Chandra sebelum diselaraskan pada `README.md` dan riwayat implementasi akhir di repositori.)*

---

## BAB V IMPLEMENTASI PROYEK

### 5.1. Langkah – langkah Pelaksanaan

Pelaksanaan pembangunan sistem UMKM Sight menempuh tahapan iteratif sebagai berikut:
1. **Perumusan Kebutuhan & Desain UML (`docs/prd/PRD.md`, `docs/uml/`):** Menetapkan kebutuhan fungsional `FR-01` s.d. `FR-13`, memodelkan 23 *use case* (`UC01`–`UC23`), 6 *activity diagram*, serta aturan perhitungan stok kritis dan *stockout*.
2. **Perancangan Skema Data & Keamanan (`mobile/supabase/schema.sql`, `web-admin/supabase/`):** Membangun 13 tabel inti (`profiles`, `stores`, `categories`, `suppliers`, `products`, `transactions`, `transaction_items`, `stock_movements`, `ml_models`, `forecasts`, `forecast_details`, `notifications`, `device_tokens`, ditambah tabel `admin_audit_log` pada modul admin), *view* `product_overview` & `store_summary`, serta fungsi RPC atomik.
3. **Pengembangan *Pipeline Machine Learning* & Layanan FastAPI (`ml-service/`):**
   - Mengimplementasikan 6 tahap *pipeline*: impor & agregasi data harian per SKU (`importer.py`, `preprocessing.py`), pengisian tanggal bolong (`0.0` pada hari tanpa penjualan), validasi minimum 28 hari riwayat, evaluasi *train-test split* pada 5 kandidat model, pelatihan model terbaik pada seluruh data, dan penghitungan prediksi 7 hari beserta interval kepercayaan 80% serta status *stockout* (`stockout.py`).
   - Membungkus inferensi dan pelatihan ke dalam FastAPI (`ml-service/api/main.py`) dengan 5 *endpoint*: `GET /health`, `GET /models`, `POST /predict`, `POST /sync-store/{store_id}`, dan `POST /train`.
   - Mengekspor kontrak OpenAPI v1.1.0 ke `docs/api/openapi.json`, mengemas Docker, dan mengotomatisasi publikasi *image* via GitHub Actions (`.github/workflows/build-ml-image.yml`) ke Azure Container Apps (`umkm-sight-ml.salmonmoss-d3ce1eae.japaneast.azurecontainerapps.io`).
4. **Pengembangan Aplikasi Mobile Flutter (`mobile/`):** Membangun aplikasi dengan pola arsitektur berbasis fitur (`analytics`, `auth`, `dashboard`, `notifications`, `products`, `splash`), *state management* BLoC, routing `GoRouter` dengan penjaga autentikasi *default-deny*, integrasi `supabase_flutter` dan *Google Sign-In*, serta layanan notifikasi FCM.
5. **Pengembangan Website Panel Admin (`web-admin/`) & *Edge Function* (`supabase/functions/`):** Membangun portal Next.js App Router dengan 9 rute halaman admin, fungsi RPC audit (`admin_rpc.sql`), kebijakan RLS admin (`admin_policies.sql`), serta *Edge Function* `daily-forecast-notify` untuk sinkronisasi harian dan penyisipan `RESTOCK_ALERT`.
6. **Penjaminan Mutu (*Quality Assurance*):** Menjalankan *unit/widget test* (`vitest`, `pytest`, `flutter test`) serta pengujian E2E antarmuka Android menggunakan Maestro terhadap 22 *test case* modul notifikasi (`TS-016`–`TS-018`) pada emulator dan perangkat fisik.

### 5.2. Teknologi atau Metode yang Digunakan

#### 5.2.1. Metode Pengembangan & Pemodelan Machine Learning
- **Metode Pengembangan Perangkat Lunak:** Iteratif-inkremental berbasis fitur dan *gap-driven remediation* (mengaudit kesenjangan rancangan PRD/UML terhadap kode menggunakan `docs/GAP.md`, lalu menutup celah per tahap dari basis data hingga antarmuka).
- **Metode *Time Series Forecasting*:** Evaluasi kompetitif lima algoritma *univariate time series* per SKU menggunakan pembagian data latih dan data uji (*holdout* sepanjang `horizon = 7` hari):
  1. `naive`: Memproyeksikan nilai hari terakhir secara konstan.
  2. `moving_average`: Rata-rata bergerak permintaan harian dalam jendela 7 hari terakhir.
  3. `seasonal_naive`: Mengulang pola permintaan hari yang sama pada minggu sebelumnya (*lag* 7 hari), efektif untuk pola belanja mingguan UMKM.
  4. `sarima`: *Seasonal AutoRegressive Integrated Moving Average* `SARIMA(1,1,1)(1,0,1,7)` dengan parameter stasioner/musiman mingguan melalui `statsmodels`.
  5. `sarima_trend`: Varian SARIMA dengan komponen *trend* linier (`trend='t'`).
- **Pemilihan Model & Estimasi *Stockout*:** Model terbaik dipilih berdasarkan nilai error uji terkecil (`WAPE` sebagai pengukur utama karena tahan terhadap hari berpenjualan nol, bersama `MAE`, `RMSE`, dan `MAPE`). Selanjutnya sistem menghitung simulasi pengurangan stok harian secara kumulatif dari hari ke-1 hingga stok `<= 0` untuk memperoleh `days_until_stockout`, mengelompokkan status (`out_of_stock`, `will_run_out`, `sufficient`, `no_forecast`), dan menyarankan kuantitas *restock*.
- **Dataset:** Pelatihan awal menggunakan dataset internal `retail_sales_ml_apl.csv` (13.740 baris penjualan sintetis 20 produk sembako pada toko `STR-001 Toko Berkah Jaya` periode `2025-01-01` s.d. `2026-11-15`) dan `retail_inventory_ml_apl.csv` (40 baris inventori), serta divalidasi lintas dataset terhadap data riil publik **Kaggle Store Item Demand**. Karena dataset awal bersifat sintetis dengan variasi harian seragam, model pada implementasi produksi dirancang agar dapat dilatih ulang secara berkala dari data transaksi nyata pengguna di Supabase melalui endpoint `POST /train` dan `POST /sync-store/{store_id}`.

#### 5.2.2. Tumpukan Teknologi (*Tech Stack*)

**Tabel 4 — Teknologi yang Digunakan**

| Kategori | Teknologi / Paket | Versi / Spesifikasi Terverifikasi | Peran dalam Sistem |
| :--- | :--- | :--- | :--- |
| **Aplikasi Mobile** | Flutter / Dart | Dart SDK `>=3.4.0 <4.0.0` | Antarmuka *cross-platform* Android untuk pemilik UMKM (`umkm_sight` v0.1.0+1) |
| | `flutter_bloc`, `equatable` | Sesuai `mobile/pubspec.yaml` | *State management* autentikasi dan alur aplikasi |
| | `go_router`, `app_links` | Sesuai `mobile/pubspec.yaml` | Navigasi rute aplikasi dan penanganan *deep link* reset kata sandi |
| | `supabase_flutter`, `google_sign_in`, `http` | Sesuai `mobile/pubspec.yaml` | Klien DB/Auth/Storage, OAuth Google, dan pemanggilan API eksternal |
| | `firebase_core`, `firebase_messaging`, `flutter_local_notifications` | Sesuai `mobile/pubspec.yaml` | Registrasi token FCM perangkat dan penayangan notifikasi lokal/push |
| **Backend & Database** | Supabase (PostgreSQL) | RLS, Views, RPC PL/pgSQL, Triggers | Penyimpanan transaksional, otorisasi per toko, trigger stok menipis (`_notify_stock`) |
| | Supabase Edge Functions | TypeScript/Deno (`daily-forecast-notify`) | Orkestrasi sinkronisasi forecast harian dan pengiriman push FCM HTTP v1 |
| **Layanan ML** | Python + FastAPI | Python 3.x, OpenAPI 3.1.0 (API v1.1.0) | Layanan REST API (`/health`, `/models`, `/predict`, `/sync-store/{store_id}`, `/train`) |
| | Pandas, NumPy, Statsmodels, Scikit-learn | Sesuai `ml-service/` | Pemrosesan deret waktu, pelatihan 5 model *forecasting*, dan kalkulasi metrik |
| **Website Panel Admin** | Next.js + React + TypeScript | Next.js `^15.5.29`, React `^19.3.1`, TS `^5.7.0` | Portal administrasi web (`umkm-sight-admin` v0.1.0) |
| | `@supabase/ssr`, `@supabase/supabase-js`, Tailwind CSS | `@supabase/ssr ^0.12.7`, Tailwind `^4.3.5` | Autentikasi sesi admin SSR dan tata letak antarmuka responsif |
| **DevOps & Cloud** | Docker, GitHub Actions, GHCR, Azure Container Apps | Workflow `build-ml-image.yml` | Containerisasi layanan ML dan *hosting* pada klaster Azure (`japaneast`) |
| **Pengujian (QA)** | Maestro, Vitest, Pytest, Flutter Test | Vitest `^5.1.2`, Pytest `9.2.0` | Pengujian UI Android E2E (`qa/maestro/`), *unit test* web admin, ML, dan widget |

### 5.3. Tantangan dan Solusi

**Tabel 5 — Tantangan dan Solusi Selama Pelaksanaan Proyek**

| No. | Tantangan yang Dihadapi | Dampak Terhadap Sistem | Solusi yang Diterapkan / Direkomendasikan |
| :---: | :--- | :--- | :--- |
| 1 | **Perbedaan arsitektur awal PRD (Laravel) vs. kecepatan integrasi lintas tim** | Jika tetap memaksakan Laravel terpisah, tim harus membangun ulang autentikasi, RLS, dan *file storage* dari nol sehingga memperlambat integrasi aplikasi *mobile*. | Melakukan pivot terstruktur (`docs/GAP.md`) ke arsitektur *Hybrid*: **Supabase** menangani Auth/PostgreSQL/RLS/Edge Function, **FastAPI** khusus inferensi ML, dan **Next.js** untuk panel admin. |
| 2 | **Ukuran artefak model `.pkl` membengkak (`~208 MB`) dan risiko inkompatibilitas versi Python/pandas** | Beban memori dan waktu muat lambat serta potensi *error* saat *unpickling* di kontainer cloud. | Menerapkan cache model ringan di `registry.py`, menyimpan metadata JSON terpisah untuk `/models`, serta mekanisme fallback `_fit_from_default_dataset` dan pelatihan ulang dinamis di FastAPI. |
| 3 | **Produk baru tidak memiliki cukup data penjualan (`< 28 hari`)** | Model deret waktu seperti SARIMA tidak dapat memprediksi secara bermakna dan berisiko mengeluarkan angka palsu. | Menambahkan validasi eksplisit `InsufficientDataError` dengan status `insufficient_data` / `no_forecast` sehingga UI menampilkan keterangan informatif kepada pengguna. |
| 4 | **Temuan Bug Duplikasi Notifikasi `LOW_STOCK` (`DEF-001` pada `TC-053`)** | Penurunan stok berulang di bawah `min_stock` memicu *trigger* `_notify_stock()` menyisipkan notifikasi belum dibaca berulang kali untuk produk yang sama. | Diidentifikasi melalui pengujian Maestro `tc053_repeated_low_stock_dedup.yaml`; solusi yang diperlukan adalah menambahkan pengecekan deduplikasi (`NOT EXISTS` notifikasi `is_read = false` untuk produk & tipe sama) di dalam fungsi *trigger* SQL. |
| 5 | **Keterbatasan konfigurasi *secret* FCM pada *Edge Function* (`TC-068`–`TC-070`) dan ketidaksesuaian *widget test* lama pasca redesain UI** | Pengiriman *push notification* jarak jauh dari Edge Function belum dapat diuji E2E, dan 8 widget test lama gagal karena perubahan teks/layout di `feat/ui-redesign`. | Memisahkan pengujian izin & pendaftaran token lokal (`TC-066`, `TC-071` Pass) dari pengiriman FCM server (`Blocked`), serta mendokumentasikan kebutuhan pembaruan *secret* server dan penyesuaian *widget test* Flutter. |

---

## BAB VI IMPLEMENTASI PROYEK (PENGUJIAN & EVALUASI)

### 6.1. Metode Pengujian

Penjaminan mutu pada **UMKM Sight** dilaksanakan melalui tiga lapis pendekatan pengujian:
1. **Pengujian Fungsional & Integrasi E2E Android (Black-Box dengan Maestro + Verifikasi Supabase):**
   - Skenario disusun dalam matriks Google Sheet proyek (`Template_Test_Scenario_UMKM_Sight`, terdiri dari tab *Test Scenario*, *Test Case*, dan *Bug Log*).
   - Pengujian dijalankan terhadap aplikasi mobile Android pada dua lingkungan nyata: emulator Android 11 (`emulator-5554` / `umkm_emulator`) untuk alur fungsional dan ukuran layar sempit `360dp`, serta perangkat fisik Android 16 (`TECNO_LJ8k`) untuk verifikasi perilaku sistem operasi modern termasuk dialog izin notifikasi Android 13+ (`POST_NOTIFICATIONS`). Setiap aksi UI diverifikasi langsung terhadap tabel database Supabase (`products`, `transactions`, `notifications`, `device_tokens`, `stores`).
2. **Pengujian Unit & Widget (*Automated Developer Tests*):**
   - `web-admin`: `npm run test` menggunakan *Vitest*.
   - `ml-service`: `pytest` pada suite `ml-service/tests/`.
   - `mobile`: `flutter test` pada suite `mobile/test/`.
3. **Evaluasi Kinerja Akurasi Model *Machine Learning*:**
   - Evaluasi *holdout* 7 hari terhadap 20 SKU internal (`retail_sales_ml_apl.csv`) serta uji pembanding menggunakan dataset riil publik *Kaggle Store Item Demand* dengan metrik **MAE**, **RMSE**, **MAPE**, dan **WAPE**.

### 6.2. Hasil Pengujian

#### 6.2.1. Rekapitulasi Skenario Pengujian Aplikasi (`Template_Test_Scenario_UMKM_Sight`)

Dari rancangan awal 94 *test case*, sebanyak **1 *test case* (`TC-063` — Berpindah tab dari halaman notifikasi)** dihapus atas persetujuan peninjauan karena perilaku antarmuka saat ini sudah dianggap sesuai tanpa keharusan alur perpindahan tab tersebut. Dengan demikian, matriks aktif mencakup **25 Skenario (`TS-001`–`TS-025`)** dengan total **93 *Test Case***.

**Tabel 8 — Rekapitulasi Skenario Pengujian dan Hasil Eksekusi QA**

| ID Skenario | Modul / Fitur | Ref. Kebutuhan | Judul Skenario | Tipe & Prioritas | Jml TC | Pass | Fail | Blocked | Not Run | Status & Catatan |
| :--- | :--- | :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `TS-001` | Autentikasi | `REQ-AUTH-01` | Login dengan kredensial valid | Fungsional (Tinggi) | 2 | 0 | 0 | 0 | 2 | In Progress (Belum dieksekusi) |
| `TS-002` | Autentikasi | `REQ-AUTH-02` | Login dengan input tidak valid atau kosong | Fungsional (Tinggi) | 4 | 0 | 0 | 0 | 4 | In Progress (Belum dieksekusi) |
| `TS-003` | Autentikasi | `REQ-AUTH-03` | Registrasi akun UMKM baru | Fungsional (Tinggi) | 4 | 0 | 0 | 0 | 4 | In Progress (Belum dieksekusi) |
| `TS-004` | Autentikasi | `REQ-AUTH-04` | Lupa dan reset kata sandi | Fungsional (Sedang) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-005` | Dashboard | `REQ-DASH-01` | Ringkasan stok dan peringatan di beranda | Fungsional (Tinggi) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-006` | Produk | `REQ-PROD-01` | Tambah produk baru | Fungsional (Tinggi) | 4 | 0 | 0 | 0 | 4 | In Progress (Belum dieksekusi) |
| `TS-007` | Produk | `REQ-PROD-02` | Edit dan arsip produk | Fungsional (Sedang) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-008` | Produk | `REQ-PROD-03` | Unggah gambar produk | Fungsional (Sedang) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-009` | Stok | `REQ-STOCK-01` | Catat stok masuk | Fungsional (Tinggi) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-010` | Stok | `REQ-STOCK-02` | Koreksi stok | Fungsional (Sedang) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-011` | Transaksi | `REQ-TRX-01` | Catat penjualan | Fungsional (Tinggi) | 5 | 0 | 0 | 0 | 5 | In Progress (Belum dieksekusi) |
| `TS-012` | Transaksi | `REQ-TRX-02` | Riwayat dan detail transaksi | Fungsional (Sedang) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-013` | Analitik | `REQ-ANL-01` | Prediksi kebutuhan stok | Fungsional (Sedang) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-014` | Profil | `REQ-PROF-01` | Perbarui profil dan data toko | Fungsional (Sedang) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-015` | Offline | `REQ-OFF-01` | Cache dan fallback saat jaringan gagal | Integrasi (Rendah) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| **`TS-016`** | **Notifikasi** | `REQ-NOTIF-01` | **Notifikasi stok menipis dibuat otomatis** | Integrasi (Tinggi) | **8** | **7** | **1** | **0** | **0** | **Fail** — `TC-053` (`DEF-001` Major): Trigger DB membuat notifikasi ganda saat stok turun berulang. |
| **`TS-017`** | **Notifikasi** | `REQ-NOTIF-02` | **Pusat notifikasi** | Fungsional (Tinggi) | **8** | **7** | **0** | **1** | **0** | **Blocked** — `TC-064` terblokir ketiadaan akun uji berstatus nol notifikasi; `TC-063` dihapus. |
| **`TS-018`** | **Notifikasi** | `REQ-NOTIF-03` | **Push notification ke perangkat Android** | Integrasi (Tinggi) | **6** | **3** | **0** | **3** | **0** | **Blocked** — `TC-068`–`TC-070` terblokir karena *secret* FCM di Edge Function belum diisi; `TC-066` & `TC-071` Pass di `TECNO_LJ8k`. |
| `TS-019` | Notifikasi | `REQ-NOTIF-04` | Notifikasi prediksi stok habis harian | Integrasi (Sedang) | 3 | 0 | 0 | 0 | 3 | In Progress (Perlu header `x-job-secret`) |
| `TS-020` | Notifikasi | `REQ-NOTIF-05` | Proteksi fungsi notifikasi | Keamanan (Tinggi) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-021` | Autentikasi | `REQ-AUTH-05` | Keluar dari aplikasi | Fungsional (Sedang) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-022` | Panel Admin | `REQ-ADM-01` | Login dan pembatasan akses panel admin | Keamanan (Tinggi) | 3 | 0 | 0 | 0 | 3 | In Progress (Belum dieksekusi) |
| `TS-023` | Panel Admin | `REQ-ADM-02` | Kelola peran dan status aktif pengguna | Fungsional (Tinggi) | 4 | 0 | 0 | 0 | 4 | In Progress (Belum dieksekusi) |
| `TS-024` | Panel Admin | `REQ-ADM-03` | Pantau pengguna, toko, model, dan notifikasi | Fungsional (Sedang) | 4 | 0 | 0 | 0 | 4 | In Progress (Belum dieksekusi) |
| `TS-025` | Analitik | `REQ-ANL-02` | Kinerja dan kegagalan layanan prediksi | Performa (Sedang) | 2 | 0 | 0 | 0 | 2 | In Progress (Belum dieksekusi) |
| **TOTAL** | | | **25 Skenario Uji** | | **93** | **17** | **1** | **4** | **71** | **Pass Rate (non-blocked dieksekusi): 94,4% (17/18)** |

**Ringkasan Temuan Cacat (*Bug Log*):**
- **`DEF-001` (Severity: Major | Skenario: `TS-016` / `TC-053`):** Fungsi *trigger* `public._notify_stock()` pada PostgreSQL belum memiliki mekanisme deduplikasi terhadap baris `notifications` yang masih berstatus `is_read = false` untuk `product_id` dan `type = 'LOW_STOCK'` yang sama. Akibatnya, ketika terjadi beberapa penjualan berturut-turut saat stok sudah berada di bawah `min_stock`, sistem menghasilkan notifikasi duplikat di Pusat Notifikasi.

#### 6.2.2. Hasil Pengujian Otomatis Komponen (*Unit & Widget Tests*)

Pengujian otomatis per modul dijalankan pada repositori dengan hasil aktual sebagai berikut:
- **Website Panel Admin (`web-admin/`):** `vitest run` pada `lib/format.test.ts` lulus **7/7 pengujian (`100%` pass)** dalam 481 ms.
- **Layanan ML (`ml-service/`):** Eksekusi `pytest --ignore=tests/test_api.py` pada lingkungan Python `3.14.8` lokal menghasilkan **42 passed, 2 failed** (dari 44 test yang terkumpul pada 7 file uji). Dua kegagalan (`test_laporan_horizon_berisi_tujuh_hari` di `tests/test_evaluate.py` dan `test_pipeline_end_to_end_menghasilkan_artefak` di `tests/test_pipeline.py`) terjadi karena pustaka `statsmodels` belum terpasang di lingkungan Python lokal tersebut, sementara `tests/test_api.py` tidak ikut dieksekusi karena ketiadaan `httpx`.
- **Aplikasi Mobile (`mobile/`):** Eksekusi `flutter test` mencatat **35 passed, 8 failed** pada 4 berkas uji (`register_page_test.dart`, `stock_in_sheet_test.dart`, `transaction_screens_test.dart`, dan `widget_test.dart`). Kegagalan disebabkan oleh perubahan teks label dan tata letak UI pasca *merge* cabang redesain tampilan (`feat/ui-redesign`) yang belum diikuti penyesuaian *selector* pada berkas *widget test* lama.

#### 6.2.3. Hasil Evaluasi Akurasi Model *Time Series* (`ml-service/README.md`)

Evaluasi model pada horizon prediksi **7 hari** terhadap 20 SKU sembako (`STR-001 Toko Berkah Jaya`, `retail_sales_ml_apl.csv`) memberikan hasil terukur sebagai berikut:
- **WAPE Median:** `12,8%` (memenuhi ambang target `<= 20%`)
- **MAPE Median:** `14,0%`
- **MAE Rata-rata/Ringkas:** `1,98` unit/hari
- **Cakupan Kelayakan:** `20/20` produk memiliki WAPE `<= 20%`
- **Distribusi Status *Stockout* Uji:** `13` produk berstatus *sufficient* (aman), `6` produk berstatus *will_run_out* (perlu *restock*), dan `1` produk berstatus *out_of_stock* (habis).
- **Benchmark Data Riil Eksternal (*Kaggle Store Item Demand*):** Mencatat **WAPE median `20,6%`** sebagai tolok ukur realistis terhadap fluktuasi data penjualan toko nyata yang lebih acak dibanding data sintetis.

### 6.3. Evaluasi Terhadap Spesifikasi

1. **Ketercapaian Kebutuhan Fungsional:** Seluruh modul inti (`auth`, `dashboard`, `products`, `transactions`/`stock`, `analytics`, `notifications`, `web-admin`, dan `ml-service`) telah diimplementasikan dalam kode. Namun, dari sisi verifikasi formal QA, baru **22 dari 93 *test case*** (modul notifikasi & push notification) yang selesai dieksekusi penuh dan terdokumentasi di lembar kerja QA, sehingga **71 *test case*** pada modul autentikasi, produk, stok, transaksi, analitik, offline, scheduler, dan panel admin masih perlu dieksekusi untuk menyatakan seluruh sistem lolos verifikasi menyeluruh.
2. **Ketercapaian Kebutuhan Non-Fungsional:** Keamanan berbasis RLS, fungsi RPC atomik, serta pembatasan akses `X-Admin-Api-Key` sudah terpasang di kode. Sementara itu, verifikasi formal metrik waktu respons `< 5 detik` (`TS-025`) dan proteksi endpoint `daily-forecast-notify` (`TS-020`) belum masuk ke log eksekusi yang telah selesai.
3. **Kesiapan Produksi:** Untuk mencapai status rilis penuh, diperlukan penyelesaian tiga agenda prioritas: perbaikan deduplikasi pada *trigger* `_notify_stock` (`DEF-001`), pengisian *secret* FCM di Supabase Edge Function untuk membuka blokir `TC-068`–`TC-070`, serta penyesuaian *widget test* Flutter dan penuntasan eksekusi `TS-001`–`TS-015` dan `TS-019`–`TS-025`.

---

## BAB VII IMPLEMENTASI PROYEK (PANDUAN PENGGUNAAN & PEMECAHAN MASALAH)

### 7.1. Cara Penggunaan

#### 7.1.1. Panduan Pengguna Utama (Pemilik UMKM — Aplikasi Mobile Android)

**Tabel 6 — Panduan Pengguna Aplikasi Mobile *UMKM Sight***

| Langkah | Fitur / Halaman | Prosedur Penggunaan | Hasil yang Diharapkan |
| :---: | :--- | :--- | :--- |
| 1 | **Registrasi & Login** (`/register`, `/login`) | Buka aplikasi, lewati *Onboarding*, lalu pilih **Daftar** (isi nama, nama toko, email, kata sandi) atau masuk menggunakan **Email/Kata Sandi** maupun tombol **Masuk dengan Google**. | Sesi terautentikasi; pengguna diarahkan ke halaman utama (*Dashboard*) dengan data toko otomatis terhubung. |
| 2 | **Mengelola Kategori, Pemasok & Produk** | Buka tab **Produk**. Gunakan tombol tambah (`+`) untuk mengisi nama barang, kode stok (`stock_code`), kategori, satuan, harga beli/jual, stok awal, `min_stock`, dan *lead time*, serta unggah foto opsional (`<= 5 MB`). | Produk baru tersimpan di database dan tampil pada katalog aktif serta ringkasan beranda. |
| 3 | **Mencatat Penjualan & Mutasi Stok** | Buka tab **Transaksi** atau tombol aksi cepat. Pilih produk terjual dan jumlahnya untuk **Catat Penjualan**, gunakan **Stok Masuk** saat barang datang dari pemasok, atau **Koreksi Stok** (dengan alasan wajib) untuk penyesuaian fisik. | Stok produk berkurang/bertambah secara atomik, riwayat transaksi tercatat, dan notifikasi `LOW_STOCK` terpicu bila stok mencapai/di bawah batas minimum. |
| 4 | **Melihat Prediksi & *Days Until Stockout*** | Buka tab **Analitik** atau ketuk detail produk (`ProductDetailScreens`). Tinjau proyeksi permintaan 7 hari ke depan, status (*sufficient*, *will_run_out*, *out_of_stock*), serta saran jumlah *restock*. | Pengguna memperoleh rekomendasi jumlah dan waktu pemesanan ulang barang (atau informasi `insufficient_data` jika penjualan belum mencapai 28 hari). |
| 5 | **Menindaklanjuti Pusat Notifikasi** | Ketuk ikon **Lonceng** pada bilah atas (*AppTopBar*). Saring notifikasi *Belum Dibaca*, ketuk item untuk menandai terbaca, atau tekan **Catat Restock** untuk langsung mengisi stok masuk. | Stok produk bertambah dan notifikasi terkait otomatis ditandai sudah dibaca (`is_read = true`). |
| 6 | **Pengaturan Profil & Notifikasi** | Buka tab **Profil**. Ubah nama pemilik, info toko, ambang hari peringatan (`alert_threshold_days`), preferensi notifikasi, atau kata sandi, lalu simpan. | Pembaruan tersimpan ke Supabase dan langsung terefleksi di antarmuka aplikasi. |

#### 7.1.2. Panduan Administrator (Pengelola Platform — Website Panel Admin)

**Tabel 7 — Panduan Administrator Website Panel Admin *UMKM Sight***

| Langkah | Rute Halaman | Prosedur Penggunaan | Hasil yang Diharapkan |
| :---: | :--- | :--- | :--- |
| 1 | **Masuk Panel Admin** (`/login`) | Masukkan email dan kata sandi akun yang memiliki `role = 'ADMIN'` di tabel `profiles`. Akun berstatus `OWNER` akan diarahkan ke `/akses-ditolak`. | Administrator masuk ke rute `/dasbor`. |
| 2 | **Memantau Dasbor Platform** (`/dasbor`) | Tinjau ringkasan jumlah UMKM terdaftar, jumlah produk dipantau, grafik penjualan harian (`admin_daily_sales`), jumlah notifikasi per tipe (`admin_notification_counts`), dan status koneksi layanan ML (`/health`). | Administrator memperoleh visibilitas kondisi operasional seluruh platform. |
| 3 | **Mengelola Pengguna & Toko** (`/pengguna`, `/toko`) | Cari akun pemilik UMKM pada `/pengguna`, ubah peran (`OWNER`/`ADMIN`) atau aktif/nonaktifkan akun. Buka `/toko` untuk melihat profil toko terdaftar. | Perubahan tersimpan melalui RPC `admin_set_role` / `admin_set_active` dan tercatat otomatis ke `admin_audit_log`. |
| 4 | **Memantau & Melatih Ulang Model ML** (`/model`) | Pantau riwayat versi model pada tabel `ml_models` beserta metrik `MAE`/`RMSE`/`MAPE`. Gunakan tombol pemicu pelatihan ulang (`POST /train`) atau aktivasi model (`admin_activate_ml_model`). | Model ML baru terlatih menggunakan data terbaru dan model tervalidasi dapat diaktifkan. |
| 5 | **Memantau & Mengekspor Log Notifikasi** (`/notifikasi`) | Tinjau log notifikasi seluruh toko, gunakan filter tipe/status, atau akses `/notifikasi/export` untuk mengunduh laporan dalam format CSV. | Data log notifikasi berhasil dipantau dan diekspor sebagai arsip audit. |

### 7.2. Pemecahan Masalah

Berikut langkah penanganan apabila pengguna atau pengelola menemukan kendala operasional:
1. **Prediksi tidak muncul dan menampilkan keterangan data belum cukup (`insufficient_data`):**
   - *Penyebab:* Produk bersangkutan belum memiliki riwayat penjualan harian minimal `28` hari di database.
   - *Solusi:* Lanjutkan pencatatan transaksi harian secara konsisten hingga minimal 28 hari terpenuhi, lalu muat ulang halaman Analitik atau jalankan sinkronisasi toko.
2. **Notifikasi *push* tidak muncul di HP Android (Android 13 ke atas):**
   - *Penyebab:* Izin notifikasi (`POST_NOTIFICATIONS`) ditolak saat pertama kali aplikasi meminta izin, atau token perangkat tidak tersimpan karena sesi belum login, atau konfigurasi kredensial FCM di sisi server *Edge Function* belum terpasang.
   - *Solusi:* Buka *Settings > Apps > UMKM Sight > Notifications* di Android untuk mengaktifkan izin notifikasi, pastikan koneksi internet stabil saat login agar `device_tokens` terdaftar, dan pastikan administrator telah mengisi *secret* Firebase pada Supabase Edge Function.
3. **Akun tidak dapat masuk ke Website Panel Admin (diarahkan ke `/akses-ditolak`):**
   - *Penyebab:* Akun tersebut terdaftar sebagai Pemilik UMKM (`OWNER`), bukan `ADMIN`.
   - *Solusi:* Gunakan aplikasi mobile untuk akun `OWNER`, atau minta administrator aktif untuk mempromosikan peran akun melalui halaman `/pengguna` (`admin_set_role`).
4. **Layanan prediksi mengembalikan galat jaringan atau sedang sibuk:**
   - *Penyebab:* *Container* FastAPI di Azure Container Apps sedang mengalami *cold start* atau gangguan konektivitas.
   - *Solusi:* Aplikasi mobile tetap dapat digunakan untuk pencatatan penjualan dan stok (data tersimpan di Supabase); ulangi permintaan prediksi beberapa saat kemudian atau cek status layanan melalui `/dasbor` Admin (`GET /health`).

---

## BAB VIII KESIMPULAN

### 8.1. Kesimpulan Tentang Keberhasilan Proyek

1. **Integrasi End-to-End Terselesaikan:** Proyek PBL **UMKM Sight** berhasil mengintegrasikan empat komponen utama secara nyata: aplikasi *mobile* Flutter (`mobile/`), layanan *Machine Learning* FastAPI (`ml-service/`) yang dideploy ke Azure Container Apps, basis data & *Edge Function* Supabase (`schema.sql`, `daily-forecast-notify`), serta Website Panel Admin berbasis Next.js 15 (`web-admin/`).
2. **Peramalan Stok Memenuhi Target Awal pada Data Uji:** *Pipeline* evaluasi 5 model *time series* mencapai **WAPE median 12,8%** dan **MAPE median 14,0%** (horizon 7 hari pada 20 SKU internal), serta dilengkapi perlindungan batas minimum 28 hari dan estimasi *days until stockout*.
3. **Penjaminan Mutu Mengidentifikasi Celah Nyata Sebelum Rilis:** Pengujian terotomasi pada 22 *test case* modul notifikasi (`TS-016`–`TS-018`) mencapai tingkat kelulusan `94,4%` pada *test case* non-blocked (`17 Pass`), namun secara jujur menemukan 1 *defect* penting (`DEF-001` duplikasi notifikasi `LOW_STOCK` pada trigger DB) serta ketergantungan konfigurasi *secret* FCM dan pembaruan 8 *widget test* yang tertinggal pasca redesain UI.

### 8.2. Rekomendasi Untuk Pengembangan Lebih Lanjut

1. **Perbaikan *Defect* & Penyelesaian Pengujian Tersisa:** Menambahkan klausa deduplikasi pada fungsi SQL `_notify_stock()` untuk menutup `DEF-001`, mengisi *secret* FCM di Supabase Edge Function (`TC-068`–`TC-070`), memperbarui 8 *widget test* Flutter agar sinkron dengan UI terbaru, dan mengeksekusi penuh 71 *test case* yang masih berstatus *Not Run* (`TS-001`–`TS-015`, `TS-019`–`TS-025`).
2. **Pelatihan Ulang Berbasis Data Penjualan Nyata:** Memanfaatkan data historis transaksi riil toko UMKM setelah operasional berjalan untuk menggantikan ketergantungan pada data sintetis awal dan mengukur kalibrasi akurasi model secara berkala.
3. **Peningkatan Fitur Operasional Lanjutan:** Menambahkan mode *offline-first* penuh dengan sinkronisasi antrean lokal saat toko mengalami gangguan jaringan, pemindaian *barcode* kamera untuk mempercepat kasir penjualan, serta perluasan *pipeline* CI/CD di GitHub Actions agar turut menjalankan `flutter test`, `pytest` (lengkap dengan `statsmodels` dan `httpx`), dan `vitest` secara otomatis pada setiap *pull request*.

---

## BAB IX DAFTAR PUSTAKA / DAFTAR REFERENSI

1. Hyndman, R. J., & Athanasopoulos, G. (2021). *Forecasting: Principles and Practice* (3rd ed.). OTexts. https://otexts.com/fpp3/
2. Dokumentasi Internal Proyek UMKM Sight — *Product Requirements Document* (`docs/prd/PRD.md`), *Gap Analysis & Architecture Remediation* (`docs/GAP.md`), dan Dokumentasi Layanan ML (`ml-service/README.md`).
3. Kontrak Antarmuka API Layanan ML UMKM Sight v1.1.0 — OpenAPI 3.1.0 (`docs/api/openapi.json`).
4. Dokumentasi Resmi Flutter & Dart — *State Management & Navigation (`go_router`, `flutter_bloc`)*. https://docs.flutter.dev/
5. Dokumentasi Resmi Supabase — *PostgreSQL Row Level Security, Database Functions (RPC), dan Edge Functions*. https://supabase.com/docs
6. Dokumentasi Resmi FastAPI & Statsmodels — *Building REST APIs dan Seasonal ARIMA Modeling*. https://fastapi.tiangolo.com/ dan https://www.statsmodels.org/
7. Dokumentasi Resmi Firebase Cloud Messaging (FCM) — *HTTP v1 API dan Integrasi Flutter*. https://firebase.google.com/docs/cloud-messaging
8. Dokumentasi Resmi Next.js & Maestro Mobile UI Testing. https://nextjs.org/docs dan https://maestro.mobile.dev/
9. Store Item Demand Forecasting Challenge Dataset — Kaggle (digunakan sebagai dataset *benchmark* eksternal dalam `ml-service/README.md`).
