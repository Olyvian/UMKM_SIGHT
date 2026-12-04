-- =============================================================================
-- UMKM Sight - Akses baca ADMIN untuk web admin
--
-- Jalankan SETELAH mobile/supabase/schema.sql. Skrip ini idempoten.
-- Policy di bawah bersifat tambahan (OR) terhadap policy *_own yang sudah ada,
-- jadi pemilik toko tetap hanya melihat datanya sendiri.
--
-- Admin hanya BISA MEMBACA. Tidak ada policy tulis untuk admin.
-- Menetapkan admin (satu kali, lewat SQL Editor):
--   update public.profiles set role = 'ADMIN' where id = '<uuid-akun-admin>';
-- =============================================================================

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
       and is_active
  );
$$;

revoke all on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

drop policy if exists "profiles_select_admin" on public.profiles;
create policy "profiles_select_admin" on public.profiles
  for select to authenticated using (public.is_admin());

drop policy if exists "stores_select_admin" on public.stores;
create policy "stores_select_admin" on public.stores
  for select to authenticated using (public.is_admin());

drop policy if exists "products_select_admin" on public.products;
create policy "products_select_admin" on public.products
  for select to authenticated using (public.is_admin());

drop policy if exists "transactions_select_admin" on public.transactions;
create policy "transactions_select_admin" on public.transactions
  for select to authenticated using (public.is_admin());

drop policy if exists "items_select_admin" on public.transaction_items;
create policy "items_select_admin" on public.transaction_items
  for select to authenticated using (public.is_admin());

drop policy if exists "movements_select_admin" on public.stock_movements;
create policy "movements_select_admin" on public.stock_movements
  for select to authenticated using (public.is_admin());

drop policy if exists "forecasts_select_admin" on public.forecasts;
create policy "forecasts_select_admin" on public.forecasts
  for select to authenticated using (public.is_admin());

drop policy if exists "forecast_details_select_admin" on public.forecast_details;
create policy "forecast_details_select_admin" on public.forecast_details
  for select to authenticated using (public.is_admin());

drop policy if exists "notifications_select_admin" on public.notifications;
create policy "notifications_select_admin" on public.notifications
  for select to authenticated using (public.is_admin());

-- Daftar produk yang perlu perhatian lintas toko (dipakai beranda admin).
-- security_invoker: RLS di atas berlaku untuk admin yang memanggilnya.
drop view if exists public.admin_restock_watch;
create view public.admin_restock_watch
with (security_invoker = true) as
select
  p.id           as product_id,
  s.id           as store_id,
  s.store_name,
  p.name         as product_name,
  p.stock_code,
  p.unit,
  p.current_stock,
  p.reorder_threshold,
  po.status,
  po.days_until_stockout
from public.product_overview po
join public.products p on p.id = po.id
join public.stores   s on s.id = p.store_id
where po.is_active
  and po.status in ('HABIS', 'RESTOCK', 'PANTAU');

grant select on public.admin_restock_watch to authenticated;
