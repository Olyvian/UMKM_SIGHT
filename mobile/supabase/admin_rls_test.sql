-- =============================================================================
-- UMKM Sight - Pengujian RLS & RPC Khusus Admin (aman: dibungkus ROLLBACK)
--
-- Prasyarat:
--   1. `schema.sql` dan `migration_admin_access.sql` sudah dijalankan.
--   2. Minimal ada 1 akun OWNER dan 1 akun ADMIN di tabel `public.profiles`.
--
-- Jalankan di Supabase SQL Editor. Transaksi diakhiri ROLLBACK sehingga tidak
-- mengubah data produksi/uji.
-- =============================================================================

begin;

do $$
declare
  v_owner_id  uuid;
  v_admin_id  uuid;
  v_cnt       bigint;
  v_forbidden boolean := false;
begin
  select id into v_owner_id
    from public.profiles
   where role = 'OWNER' and is_active = true
   limit 1;

  select id into v_admin_id
    from public.profiles
   where role = 'ADMIN' and is_active = true
   limit 1;

  if v_owner_id is null then
    raise exception 'Tidak ditemukan akun OWNER aktif untuk pengujian.';
  end if;

  if v_admin_id is null then
    raise exception 'Tidak ditemukan akun ADMIN aktif. Jadikan 1 akun ADMIN dulu lewat UPDATE public.profiles SET role = ''ADMIN'' ...';
  end if;

  -- =========================================================================
  -- UJI 1: Simulasi sebagai OWNER
  -- =========================================================================
  perform set_config(
    'request.jwt.claims',
    json_build_object('sub', v_owner_id, 'role', 'authenticated')::text,
    true
  );
  execute 'set local role authenticated';

  -- 1a. is_admin() harus FALSE
  if public.is_admin() then
    raise exception 'GAGAL: is_admin() mengembalikan TRUE untuk OWNER!';
  end if;

  -- 1b. OWNER hanya boleh melihat 1 profil (miliknya sendiri)
  select count(*) into v_cnt from public.profiles;
  if v_cnt <> 1 then
    raise exception 'GAGAL: OWNER bisa melihat % profil (seharusnya 1)!', v_cnt;
  end if;

  -- 1c. OWNER memanggil admin_list_users() harus ditolak FORBIDDEN
  begin
    perform * from public.admin_list_users();
  exception when others then
    if sqlerrm like '%FORBIDDEN%' then
      v_forbidden := true;
    else
      raise;
    end if;
  end;
  if not v_forbidden then
    raise exception 'GAGAL: OWNER seharusnya ditolak memanggil admin_list_users()!';
  end if;

  -- =========================================================================
  -- UJI 2: Simulasi sebagai ADMIN
  -- =========================================================================
  execute 'reset role';
  perform set_config(
    'request.jwt.claims',
    json_build_object('sub', v_admin_id, 'role', 'authenticated')::text,
    true
  );
  execute 'set local role authenticated';

  -- 2a. is_admin() harus TRUE
  if not public.is_admin() then
    raise exception 'GAGAL: is_admin() mengembalikan FALSE untuk ADMIN!';
  end if;

  -- 2b. ADMIN bisa melihat >= 2 profil (OWNER + ADMIN)
  select count(*) into v_cnt from public.profiles;
  if v_cnt < 2 then
    raise exception 'GAGAL: ADMIN hanya melihat % profil (harapan >= 2)!', v_cnt;
  end if;

  -- 2c. ADMIN bisa memanggil admin_list_users() dan admin_dashboard_summary()
  select count(*) into v_cnt from public.admin_list_users();
  if v_cnt < 2 then
    raise exception 'GAGAL: admin_list_users() mengembalikan % baris (harapan >= 2)!', v_cnt;
  end if;

  perform * from public.admin_dashboard_summary();

  -- 2d. ADMIN tidak boleh menonaktifkan dirinya sendiri
  v_forbidden := false;
  begin
    perform public.admin_set_user_active(v_admin_id, false);
  exception when others then
    if sqlerrm like '%SELF_DEACTIVATE_FORBIDDEN%' then
      v_forbidden := true;
    else
      raise;
    end if;
  end;
  if not v_forbidden then
    raise exception 'GAGAL: ADMIN seharusnya dicegah menonaktifkan dirinya sendiri!';
  end if;

  raise notice 'SEMUA PENGUJIAN RLS & RPC ADMIN LULUS (OWNER terisolasi, ADMIN diizinkan).';
end $$;

rollback;
