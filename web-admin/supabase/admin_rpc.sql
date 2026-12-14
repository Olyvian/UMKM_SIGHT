-- =============================================================================
-- UMKM Sight - Fungsi & log audit untuk web admin
--
-- Jalankan SETELAH admin_policies.sql. Skrip ini idempoten.
-- Semua aksi tulis admin lewat fungsi ini (bukan UPDATE langsung), supaya
-- pengecekan peran dan pencatatan audit tidak bisa dilewati dari klien.
-- =============================================================================

create table if not exists public.admin_audit_log (
  id          bigint generated always as identity primary key,
  actor_id    uuid not null references public.profiles (id) on delete cascade,
  action      text not null,
  target_id   uuid references public.profiles (id) on delete set null,
  detail      jsonb not null default '{}'::jsonb,
  created_at  timestamptz not null default now()
);

create index if not exists admin_audit_log_created_idx
  on public.admin_audit_log (created_at desc);

alter table public.admin_audit_log enable row level security;

drop policy if exists "audit_select_admin" on public.admin_audit_log;
create policy "audit_select_admin" on public.admin_audit_log
  for select to authenticated using (public.is_admin());

revoke all on public.admin_audit_log from anon, authenticated;
grant select on public.admin_audit_log to authenticated;

-- Jumlah notifikasi per tipe dalam p_days hari terakhir (untuk dasbor).
create or replace function public.admin_notification_counts(p_days integer default 30)
returns table (type text, total bigint)
language sql
stable
security invoker
set search_path = ''
as $$
  select n.type, count(*)::bigint
    from public.notifications n
   where n.sent_at >= now() - make_interval(days => p_days)
   group by n.type;
$$;

-- Jumlah transaksi penjualan per hari (zona Asia/Jakarta) untuk dasbor.
create or replace function public.admin_daily_sales(p_days integer default 7)
returns table (day date, total bigint)
language sql
stable
security invoker
set search_path = ''
as $$
  select (t.transaction_date at time zone 'Asia/Jakarta')::date as day,
         count(*)::bigint
    from public.transactions t
   where t.transaction_type = 'SALE'
     and t.transaction_date >= now() - make_interval(days => p_days)
   group by 1;
$$;

-- Ubah peran akun (OWNER/ADMIN). Admin tidak bisa menurunkan dirinya sendiri.
create or replace function public.admin_set_role(p_user uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
  v_old   text;
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN' using errcode = '42501';
  end if;
  if p_role not in ('OWNER', 'ADMIN') then
    raise exception 'INVALID_ROLE' using errcode = '22023';
  end if;
  if p_user = v_actor and p_role <> 'ADMIN' then
    raise exception 'SELF_DEMOTE' using errcode = '22023';
  end if;

  select role into v_old from public.profiles where id = p_user;
  if not found then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;

  update public.profiles set role = p_role where id = p_user;

  insert into public.admin_audit_log (actor_id, action, target_id, detail)
  values (v_actor, 'SET_ROLE', p_user, jsonb_build_object('dari', v_old, 'ke', p_role));
end;
$$;

-- Aktifkan / nonaktifkan akun. Admin tidak bisa menonaktifkan dirinya sendiri.
create or replace function public.admin_set_active(p_user uuid, p_active boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor uuid := (select auth.uid());
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN' using errcode = '42501';
  end if;
  if p_user = v_actor and not p_active then
    raise exception 'SELF_DEACTIVATE' using errcode = '22023';
  end if;

  update public.profiles set is_active = p_active where id = p_user;
  if not found then
    raise exception 'NOT_FOUND' using errcode = 'P0002';
  end if;

  insert into public.admin_audit_log (actor_id, action, target_id, detail)
  values (v_actor, 'SET_ACTIVE', p_user, jsonb_build_object('aktif', p_active));
end;
$$;

revoke all on function public.admin_notification_counts(integer) from public, anon;
revoke all on function public.admin_daily_sales(integer) from public, anon;
revoke all on function public.admin_set_role(uuid, text) from public, anon;
revoke all on function public.admin_set_active(uuid, boolean) from public, anon;

grant execute on function public.admin_notification_counts(integer) to authenticated;
grant execute on function public.admin_daily_sales(integer) to authenticated;
grant execute on function public.admin_set_role(uuid, text) to authenticated;
grant execute on function public.admin_set_active(uuid, boolean) to authenticated;

-- =============================================================================
-- Seed data demo (4 produk + transaksi 40 hari) untuk toko tertentu (keperluan demo ML).
-- =============================================================================
create or replace function public.admin_seed_store_demo(
  p_store_id uuid,
  p_days integer default 40
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor        uuid := (select auth.uid());
  v_owner_id     uuid;
  v_days         integer := greatest(7, least(coalesce(p_days, 40), 90));
  v_prod_count   integer := 0;
  v_tx_count     integer := 0;
  v_pid          uuid;
  v_stock        integer;
  v_day          integer;
  v_dt           timestamptz;
  v_qty          integer;
  v_tx_id        uuid;
  v_inv          text;
  v_spec         record;
  v_specs        jsonb := '[
    {"code":"DEMO-BRS-5KG","name":"Beras Premium 5kg","unit":"karung","price":72000,"thresh":8,"base":4,"init":45},
    {"code":"DEMO-MYK-1L","name":"Minyak Goreng 1L","unit":"botol","price":18500,"thresh":12,"base":7,"init":70},
    {"code":"DEMO-GUL-1KG","name":"Gula Pasir 1kg","unit":"bungkus","price":17000,"thresh":10,"base":6,"init":60},
    {"code":"DEMO-KPI-200","name":"Kopi Bubuk 200g","unit":"bungkus","price":22000,"thresh":8,"base":5,"init":50}
  ]'::jsonb;
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN' using errcode = '42501';
  end if;

  select user_id into v_owner_id from public.stores where id = p_store_id;
  if not found then
    raise exception 'STORE_NOT_FOUND' using errcode = 'P0002';
  end if;

  for v_spec in
    select
      x->>'code' as code,
      x->>'name' as name,
      x->>'unit' as unit,
      (x->>'price')::numeric as price,
      (x->>'thresh')::integer as thresh,
      (x->>'base')::integer as base_demand,
      (x->>'init')::integer as init_stock
    from jsonb_array_elements(v_specs) as x
  loop
    select id, current_stock into v_pid, v_stock
      from public.products
     where store_id = p_store_id and stock_code = v_spec.code;

    if not found then
      insert into public.products (
        store_id, stock_code, name, unit, unit_price,
        current_stock, reorder_threshold, is_monitored, is_active
      )
      values (
        p_store_id, v_spec.code, v_spec.name, v_spec.unit, v_spec.price,
        v_spec.init_stock, v_spec.thresh, true, true
      )
      returning id, current_stock into v_pid, v_stock;
      v_prod_count := v_prod_count + 1;
    end if;

    for v_day in reverse v_days..1 loop
      v_dt := date_trunc('day', now() at time zone 'Asia/Jakarta') - make_interval(days => v_day) + interval '10 hours';

      -- Restock mingguan agar stok tetap realistis selama periode riwayat
      if v_day = v_days or (v_day % 7 = 0 and v_stock < v_spec.init_stock) then
        v_qty := v_spec.base_demand * 7;
        v_inv := 'DEMO-IN-' || replace(v_spec.code, 'DEMO-', '') || '-' || to_char(v_dt, 'YYYYMMDD') || '-' || substr(gen_random_uuid()::text, 1, 4);
        insert into public.transactions (store_id, invoice_no, transaction_type, transaction_date, total_amount, note)
        values (p_store_id, v_inv, 'PURCHASE', v_dt, v_qty * v_spec.price, 'Demo restock mingguan')
        returning id into v_tx_id;

        insert into public.transaction_items (transaction_id, store_id, product_id, quantity, unit_price)
        values (v_tx_id, p_store_id, v_pid, v_qty, v_spec.price);

        insert into public.stock_movements (store_id, product_id, transaction_id, movement_type, quantity, stock_before, stock_after, note, created_at)
        values (p_store_id, v_pid, v_tx_id, 'IN', v_qty, v_stock, v_stock + v_qty, 'Demo restock', v_dt);

        v_stock := v_stock + v_qty;
        v_tx_count := v_tx_count + 1;
      end if;

      -- Penjualan harian dengan pola berbeda tiap produk agar model ML bervariasi:
      -- 1) DEMO-BRS-5KG : tren naik bertahap (cocok untuk SARIMA-Trend)
      -- 2) DEMO-MYK-1L  : pola mingguan kuat akhir pekan (cocok untuk Seasonal Naive / SARIMA)
      -- 3) DEMO-GUL-1KG : fluktuasi acak di sekitar rata-rata (cocok untuk Moving Average)
      -- 4) DEMO-KPI-200 : stabil / konstan per minggu (cocok untuk Naive)
      v_qty := case v_spec.code
        when 'DEMO-BRS-5KG' then greatest(1, 2 + ((v_days - v_day) / 7) + (v_day % 2))
        when 'DEMO-MYK-1L'  then case extract(dow from v_dt)::integer
                                   when 0 then 14
                                   when 6 then 12
                                   when 5 then 7
                                   else 3
                                 end
        when 'DEMO-GUL-1KG' then 4 + ((v_day * 7 + 3) % 5)
        else case when v_day <= 14 then 6 else 4 end
      end;
      if v_stock >= v_qty then
        v_inv := 'DEMO-OUT-' || replace(v_spec.code, 'DEMO-', '') || '-' || to_char(v_dt, 'YYYYMMDD') || '-' || substr(gen_random_uuid()::text, 1, 4);
        insert into public.transactions (store_id, invoice_no, transaction_type, transaction_date, total_amount, note)
        values (p_store_id, v_inv, 'SALE', v_dt + interval '4 hours', v_qty * v_spec.price, 'Demo penjualan harian')
        returning id into v_tx_id;

        insert into public.transaction_items (transaction_id, store_id, product_id, quantity, unit_price)
        values (v_tx_id, p_store_id, v_pid, v_qty, v_spec.price);

        insert into public.stock_movements (store_id, product_id, transaction_id, movement_type, quantity, stock_before, stock_after, note, created_at)
        values (p_store_id, v_pid, v_tx_id, 'OUT', v_qty, v_stock, v_stock - v_qty, 'Demo penjualan', v_dt + interval '4 hours');

        v_stock := v_stock - v_qty;
        v_tx_count := v_tx_count + 1;
      end if;
    end loop;

    update public.products set current_stock = v_stock where id = v_pid;
  end loop;

  insert into public.admin_audit_log (actor_id, action, target_id, detail)
  values (
    v_actor,
    'SEED_DEMO',
    v_owner_id,
    jsonb_build_object('store_id', p_store_id, 'days', v_days, 'products_created', v_prod_count, 'transactions_created', v_tx_count)
  );

  return jsonb_build_object(
    'products_created', v_prod_count,
    'transactions_created', v_tx_count
  );
end;
$$;

-- =============================================================================
-- Import CSV produk & transaksi untuk toko tertentu dari web admin.
-- Format tiap elemen p_items:
-- { stock_code, name, unit, unit_price, reorder_threshold, date, type ('SALE'|'PURCHASE'), quantity, note }
-- =============================================================================
create or replace function public.admin_import_store_data(
  p_store_id uuid,
  p_items jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor        uuid := (select auth.uid());
  v_owner_id     uuid;
  v_prod_count   integer := 0;
  v_tx_count     integer := 0;
  v_pid          uuid;
  v_stock        integer;
  v_price        numeric;
  v_tx_id        uuid;
  v_inv          text;
  v_dt           timestamptz;
  v_new_stock    integer;
  v_row          record;
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN' using errcode = '42501';
  end if;

  select user_id into v_owner_id from public.stores where id = p_store_id;
  if not found then
    raise exception 'STORE_NOT_FOUND' using errcode = 'P0002';
  end if;

  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'EMPTY_IMPORT' using errcode = '22023';
  end if;

  for v_row in
    select
      coalesce(nullif(trim(x->>'stock_code'), ''), 'SKU-' || substr(md5(coalesce(x->>'name', '')), 1, 6)) as stock_code,
      coalesce(nullif(trim(x->>'name'), ''), 'Produk Import') as name,
      coalesce(nullif(trim(x->>'unit'), ''), 'pcs') as unit,
      greatest(0, coalesce((x->>'unit_price')::numeric, 0)) as unit_price,
      greatest(0, coalesce((x->>'reorder_threshold')::integer, 5)) as reorder_threshold,
      coalesce(nullif(trim(x->>'date'), ''), to_char(now(), 'YYYY-MM-DD')) as tx_date,
      upper(coalesce(nullif(trim(x->>'type'), ''), 'SALE')) as tx_type,
      greatest(0, coalesce((x->>'quantity')::integer, 0)) as quantity,
      nullif(trim(x->>'note'), '') as note
    from jsonb_array_elements(p_items) as x
    order by coalesce(nullif(trim(x->>'date'), ''), to_char(now(), 'YYYY-MM-DD')) asc
  loop
    select id, current_stock, unit_price into v_pid, v_stock, v_price
      from public.products
     where store_id = p_store_id and stock_code = v_row.stock_code;

    if not found then
      insert into public.products (
        store_id, stock_code, name, unit, unit_price,
        current_stock, reorder_threshold, is_monitored, is_active
      )
      values (
        p_store_id, v_row.stock_code, v_row.name, v_row.unit, v_row.unit_price,
        0, v_row.reorder_threshold, true, true
      )
      returning id, current_stock, unit_price into v_pid, v_stock, v_price;
      v_prod_count := v_prod_count + 1;
    end if;

    if v_row.quantity > 0 and v_row.tx_type in ('SALE', 'PURCHASE') then
      v_dt := (v_row.tx_date::date)::timestamptz + interval '12 hours';
      v_inv := 'IMP-' || to_char(v_dt, 'YYYYMMDD') || '-' || substr(gen_random_uuid()::text, 1, 6);

      if v_row.tx_type = 'PURCHASE' then
        v_new_stock := v_stock + v_row.quantity;
      else
        v_new_stock := greatest(0, v_stock - v_row.quantity);
      end if;

      insert into public.transactions (store_id, invoice_no, transaction_type, transaction_date, total_amount, note)
      values (p_store_id, v_inv, v_row.tx_type, v_dt, v_row.quantity * coalesce(nullif(v_row.unit_price, 0), v_price), coalesce(v_row.note, 'Import CSV Admin'))
      returning id into v_tx_id;

      insert into public.transaction_items (transaction_id, store_id, product_id, quantity, unit_price)
      values (v_tx_id, p_store_id, v_pid, v_row.quantity, coalesce(nullif(v_row.unit_price, 0), v_price));

      insert into public.stock_movements (store_id, product_id, transaction_id, movement_type, quantity, stock_before, stock_after, note, created_at)
      values (
        p_store_id, v_pid, v_tx_id,
        case when v_row.tx_type = 'PURCHASE' then 'IN' else 'OUT' end,
        v_row.quantity, v_stock, v_new_stock,
        coalesce(v_row.note, 'Import CSV Admin'), v_dt
      );

      update public.products set current_stock = v_new_stock where id = v_pid;
      v_tx_count := v_tx_count + 1;
    end if;
  end loop;

  insert into public.admin_audit_log (actor_id, action, target_id, detail)
  values (
    v_actor,
    'IMPORT_CSV',
    v_owner_id,
    jsonb_build_object('store_id', p_store_id, 'products_created', v_prod_count, 'transactions_created', v_tx_count)
  );

  return jsonb_build_object(
    'products_created', v_prod_count,
    'transactions_created', v_tx_count
  );
end;
$$;

revoke all on function public.admin_seed_store_demo(uuid, integer) from public, anon;
revoke all on function public.admin_import_store_data(uuid, jsonb) from public, anon;
grant execute on function public.admin_seed_store_demo(uuid, integer) to authenticated;
grant execute on function public.admin_import_store_data(uuid, jsonb) to authenticated;

-- =============================================================================
-- Hapus produk milik user dari web admin (beserta riwayat mutasi & prediksi terkait).
-- =============================================================================
create or replace function public.admin_delete_product(p_product_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor    uuid := (select auth.uid());
  v_store_id uuid;
  v_owner_id uuid;
  v_name     text;
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN' using errcode = '42501';
  end if;

  select p.store_id, s.user_id, p.name
    into v_store_id, v_owner_id, v_name
    from public.products p
    join public.stores s on s.id = p.store_id
   where p.id = p_product_id;

  if not found then
    raise exception 'PRODUCT_NOT_FOUND' using errcode = 'P0002';
  end if;

  delete from public.stock_movements where product_id = p_product_id;
  delete from public.transaction_items where product_id = p_product_id;
  delete from public.forecasts where product_id = p_product_id;
  delete from public.products where id = p_product_id;

  insert into public.admin_audit_log (actor_id, action, target_id, detail)
  values (
    v_actor,
    'DELETE_PRODUCT',
    v_owner_id,
    jsonb_build_object('store_id', v_store_id, 'product_id', p_product_id, 'name', v_name)
  );
end;
$$;

-- =============================================================================
-- Hapus transaksi milik user dari web admin (beserta item & mutasi terkait).
-- =============================================================================
create or replace function public.admin_delete_transaction(p_transaction_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor    uuid := (select auth.uid());
  v_store_id uuid;
  v_owner_id uuid;
  v_inv      text;
  v_tx_type  text;
  v_item     record;
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN' using errcode = '42501';
  end if;

  select t.store_id, s.user_id, t.invoice_no, t.transaction_type
    into v_store_id, v_owner_id, v_inv, v_tx_type
    from public.transactions t
    join public.stores s on s.id = t.store_id
   where t.id = p_transaction_id;

  if not found then
    raise exception 'TRANSACTION_NOT_FOUND' using errcode = 'P0002';
  end if;

  -- Kembalikan stok produk sesuai transaksi yang dihapus
  for v_item in
    select product_id, quantity from public.transaction_items where transaction_id = p_transaction_id
  loop
    if v_tx_type = 'SALE' then
      update public.products
         set current_stock = current_stock + v_item.quantity
       where id = v_item.product_id;
    elsif v_tx_type = 'PURCHASE' then
      update public.products
         set current_stock = greatest(0, current_stock - v_item.quantity)
       where id = v_item.product_id;
    end if;
  end loop;

  delete from public.stock_movements where transaction_id = p_transaction_id;
  delete from public.transaction_items where transaction_id = p_transaction_id;
  delete from public.transactions where id = p_transaction_id;

  insert into public.admin_audit_log (actor_id, action, target_id, detail)
  values (
    v_actor,
    'DELETE_TRANSACTION',
    v_owner_id,
    jsonb_build_object('store_id', v_store_id, 'transaction_id', p_transaction_id, 'invoice_no', v_inv)
  );
end;
$$;

revoke all on function public.admin_delete_product(uuid) from public, anon;
revoke all on function public.admin_delete_transaction(uuid) from public, anon;
grant execute on function public.admin_delete_product(uuid) to authenticated;
grant execute on function public.admin_delete_transaction(uuid) to authenticated;

-- =============================================================================
-- Hapus SEMUA produk, transaksi, mutasi stok, dan prediksi milik satu toko.
-- =============================================================================
create or replace function public.admin_clear_store_data(p_store_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor    uuid := (select auth.uid());
  v_owner_id uuid;
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN' using errcode = '42501';
  end if;

  select user_id into v_owner_id from public.stores where id = p_store_id;
  if not found then
    raise exception 'STORE_NOT_FOUND' using errcode = 'P0002';
  end if;

  delete from public.forecasts where store_id = p_store_id;
  delete from public.stock_movements where store_id = p_store_id;
  delete from public.transaction_items where store_id = p_store_id;
  delete from public.transactions where store_id = p_store_id;
  delete from public.products where store_id = p_store_id;

  insert into public.admin_audit_log (actor_id, action, target_id, detail)
  values (
    v_actor,
    'CLEAR_STORE_DATA',
    v_owner_id,
    jsonb_build_object('store_id', p_store_id)
  );
end;
$$;

revoke all on function public.admin_clear_store_data(uuid) from public, anon;
grant execute on function public.admin_clear_store_data(uuid) to authenticated;
