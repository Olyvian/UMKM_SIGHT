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
