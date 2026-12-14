-- =============================================================================
-- UMKM Sight: Seed Produk Kustom + Penjualan 30 Hari (TANPA Forecast/ML)
--
-- Tujuan:
--   Mengisi 3 produk baru beserta riwayat penjualan harian selama 30 hari
--   ke belakang di `stock_movements`, tanpa mengisi `forecasts` atau
--   `ml_models` — sehingga cocok untuk menguji tombol "Hitung Ulang Prediksi"
--   (`live_fit` >= 28 hari) dari kondisi awal belum ada prediksi ML.
--
-- Cara pakai:
--   1. Register akun toko baru terlebih dahulu di aplikasi Flutter.
--   2. Ganti `'email-toko-baru@gmail.com'` di bawah dengan email akun tersebut.
--   3. Jalankan script ini di Supabase Dashboard -> SQL Editor.
-- =============================================================================

do $$
declare
  v_email    text := 'email-toko-baru@gmail.com';
  v_store_id uuid;
  v_prod_id  uuid;
  v_day      integer;
  v_qty      integer;
  v_stock    integer;
  r          record;
begin
  select s.id into v_store_id
  from public.stores s
  join auth.users u on u.id = s.user_id
  where u.email = v_email;

  if v_store_id is null then
    raise exception 'Toko untuk email % tidak ditemukan. Pastikan sudah register di aplikasi.', v_email;
  end if;

  for r in
    select *
    from (values
      ('KOP-250-01', 'Kopi Bubuk 250g',    'pak',     18000, 45, 15, 5),
      ('TEH-100-02', 'Teh Celup 100g',     'kotak',    9500, 12, 10, 4),
      ('ROT-TWR-03', 'Roti Tawar Kupas',   'bungkus', 15000, 60, 12, 6)
    ) as t(stock_code, name, unit, unit_price, current_stock, reorder_threshold, base_qty)
  loop
    insert into public.products (
      store_id, stock_code, name, unit, unit_price,
      current_stock, reorder_threshold, is_monitored, is_active
    )
    values (
      v_store_id, r.stock_code, r.name, r.unit, r.unit_price,
      r.current_stock, r.reorder_threshold, true, true
    )
    on conflict (store_id, stock_code) do update set
      name = excluded.name,
      unit = excluded.unit,
      unit_price = excluded.unit_price,
      current_stock = excluded.current_stock,
      reorder_threshold = excluded.reorder_threshold,
      is_active = true
    returning id into v_prod_id;

    -- Bersihkan riwayat seed sebelumnya untuk produk ini agar tidak dobel jika dijalankan ulang
    delete from public.stock_movements
    where store_id = v_store_id
      and product_id = v_prod_id
      and note = 'Seed penjualan 30 hari';

    v_stock := r.current_stock + (r.base_qty * 40);

    -- Buat riwayat penjualan harian 40 hari ke belakang (H-39 s/d H-0)
    -- agar mencukupi minimal 28 hari latih + 7 hari uji (35 hari) pada live_fit.
    for v_day in reverse 39..0 loop
      v_qty := r.base_qty + (v_day % 4);
      insert into public.stock_movements (
        store_id, product_id, movement_type, quantity,
        stock_before, stock_after, note, created_at
      )
      values (
        v_store_id,
        v_prod_id,
        'OUT',
        v_qty,
        v_stock,
        greatest(0, v_stock - v_qty),
        'Seed penjualan 30 hari',
        now() - make_interval(days => v_day)
      );
      v_stock := greatest(0, v_stock - v_qty);
    end loop;
  end loop;
end $$;
