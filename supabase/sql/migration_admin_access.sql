-- -----------------------------------------------------------------------------
-- 1. Fungsi helper: cek apakah pengguna saat ini adalah ADMIN aktif
--    Memakai SECURITY DEFINER agar dapat dipanggil di dalam policy RLS
--    public.profiles tanpa memicu rekursi tak terbatas.
-- -----------------------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles
    where id = (select auth.uid())
      and role = 'ADMIN'
      and is_active = true
  );
$$;


-- -----------------------------------------------------------------------------
-- 2. RLS Policy khusus ADMIN (baca lintas toko untuk UC20 - UC23)
--    Policy *_own untuk OWNER tetap utuh dan tidak diubah.
-- -----------------------------------------------------------------------------
drop policy if exists "profiles_admin_select_all" on public.profiles;
create policy "profiles_admin_select_all" on public.profiles
  for select to authenticated
  using (public.is_admin());

drop policy if exists "stores_admin_select_all" on public.stores;
create policy "stores_admin_select_all" on public.stores
  for select to authenticated
  using (public.is_admin());

drop policy if exists "products_admin_select_all" on public.products;
create policy "products_admin_select_all" on public.products
  for select to authenticated
  using (public.is_admin());

drop policy if exists "transactions_admin_select_all" on public.transactions;
create policy "transactions_admin_select_all" on public.transactions
  for select to authenticated
  using (public.is_admin());

drop policy if exists "forecasts_admin_select_all" on public.forecasts;
create policy "forecasts_admin_select_all" on public.forecasts
  for select to authenticated
  using (public.is_admin());

drop policy if exists "forecast_details_admin_select_all" on public.forecast_details;
create policy "forecast_details_admin_select_all" on public.forecast_details
  for select to authenticated
  using (public.is_admin());

drop policy if exists "notifications_admin_select_all" on public.notifications;
create policy "notifications_admin_select_all" on public.notifications
  for select to authenticated
  using (public.is_admin());


-- -----------------------------------------------------------------------------
-- 3. RPC Aman Khusus Admin
-- -----------------------------------------------------------------------------

-- 3a. UC20: Daftar semua pengguna + email + toko + ringkasan produk & transaksi
create or replace function public.admin_list_users()
returns table (
  user_id            uuid,
  email              text,
  name               text,
  role               text,
  is_active          boolean,
  created_at         timestamptz,
  store_id           uuid,
  store_name         text,
  address            text,
  phone              text,
  product_count      bigint,
  transaction_count  bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN: hanya admin aktif yang diizinkan mengakses daftar pengguna.';
  end if;

  return query
  select
    p.id                                   as user_id,
    u.email::text                          as email,
    p.name                                 as name,
    p.role                                 as role,
    p.is_active                            as is_active,
    p.created_at                           as created_at,
    s.id                                   as store_id,
    s.store_name                           as store_name,
    s.address                              as address,
    s.phone                                as phone,
    coalesce(prod.cnt, 0)::bigint          as product_count,
    coalesce(tx.cnt, 0)::bigint            as transaction_count
  from public.profiles p
  join auth.users u on u.id = p.id
  left join public.stores s on s.user_id = p.id
  left join (
    select pr.store_id, count(*) as cnt
    from public.products pr
    where pr.is_active = true
    group by pr.store_id
  ) prod on prod.store_id = s.id
  left join (
    select tr.store_id, count(*) as cnt
    from public.transactions tr
    group by tr.store_id
  ) tx on tx.store_id = s.id
  order by p.created_at desc;
end;
$$;


-- 3b. UC20: Aktifkan / nonaktifkan akun pengguna (tidak boleh menonaktifkan diri sendiri)
create or replace function public.admin_set_user_active(
  p_user_id   uuid,
  p_is_active boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN: hanya admin aktif yang diizinkan mengubah status pengguna.';
  end if;

  if p_user_id = auth.uid() and not p_is_active then
    raise exception 'SELF_DEACTIVATE_FORBIDDEN: admin tidak dapat menonaktifkan akunnya sendiri.';
  end if;

  update public.profiles
     set is_active = p_is_active
   where id = p_user_id;

  if not found then
    raise exception 'USER_NOT_FOUND: pengguna % tidak ditemukan.', p_user_id;
  end if;
end;
$$;


-- 3c. UC21/UC22: Aktivasi / rollback versi model ML secara atomik
create or replace function public.admin_activate_ml_model(
  p_model_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN: hanya admin aktif yang diizinkan mengaktifkan model ML.';
  end if;

  if not exists (select 1 from public.ml_models where id = p_model_id) then
    raise exception 'MODEL_NOT_FOUND: model ML % tidak ditemukan.', p_model_id;
  end if;

  update public.ml_models
     set is_active = false
   where is_active = true
     and id <> p_model_id;

  update public.ml_models
     set is_active = true
   where id = p_model_id;
end;
$$;


-- 3d. Ringkasan KPI global untuk Dashboard Web Panel Admin
create or replace function public.admin_dashboard_summary()
returns table (
  total_users            bigint,
  active_stores          bigint,
  total_products         bigint,
  out_of_stock_products  bigint,
  restock_products       bigint,
  total_notifications    bigint,
  unread_notifications   bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'FORBIDDEN: hanya admin aktif yang diizinkan melihat ringkasan sistem.';
  end if;

  return query
  select
    (select count(*) from public.profiles where role = 'OWNER')::bigint,
    (select count(*) from public.stores s join public.profiles p on p.id = s.user_id where p.is_active = true)::bigint,
    (select count(*) from public.products where is_active = true)::bigint,
    (select count(*) from public.products where is_active = true and current_stock <= 0)::bigint,
    (select count(*) from public.products where is_active = true and current_stock > 0 and current_stock <= reorder_threshold)::bigint,
    (select count(*) from public.notifications)::bigint,
    (select count(*) from public.notifications where is_read = false)::bigint;
end;
$$;


-- -----------------------------------------------------------------------------
-- 4. Hak akses eksekusi fungsi (hanya authenticated, BUKAN anon/public)
-- -----------------------------------------------------------------------------
revoke all on function public.is_admin()                             from public, anon;
revoke all on function public.admin_list_users()                     from public, anon;
revoke all on function public.admin_set_user_active(uuid, boolean)   from public, anon;
revoke all on function public.admin_activate_ml_model(uuid)          from public, anon;
revoke all on function public.admin_dashboard_summary()              from public, anon;

grant execute on function public.is_admin()                           to authenticated;
grant execute on function public.admin_list_users()                   to authenticated;
grant execute on function public.admin_set_user_active(uuid, boolean) to authenticated;
grant execute on function public.admin_activate_ml_model(uuid)        to authenticated;
grant execute on function public.admin_dashboard_summary()            to authenticated;


-- -----------------------------------------------------------------------------
-- 5. CONTOH MENJADIKAN 1 AKUN SEBAGAI ADMIN (jalankan terpisah sesuai emailmu)
-- -----------------------------------------------------------------------------
-- update public.profiles
--    set role = 'ADMIN'
--  where id = (select id from auth.users where email = 'admin@umkmsight.com');
