-- GAP-05: Scheduler harian forecast + notifikasi RESTOCK_ALERT (Supabase Edge Function + pg_cron)
-- Jalankan di Supabase SQL Editor setelah deploy Edge Function `daily-forecast-notify`.
--
-- Prasyarat:
-- 1) Deploy function:
--      supabase functions deploy daily-forecast-notify
-- 2) Set secrets function (Supabase Dashboard > Edge Functions > Secrets):
--      DAILY_NOTIFY_SECRET=...
--      ML_API_URL=https://<ml-service-host>
--      ML_API_SECRET=...            (harus sama dengan ML_API_SECRET di ml-service)
--      FCM_PROJECT_ID=...
--      FCM_CLIENT_EMAIL=...
--      FCM_PRIVATE_KEY=-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----
--      FORECAST_MAX_AGE_HOURS=24    (opsional)
--      NOTIFY_DEDUPE_HOURS=24       (opsional)
-- 3) Aktifkan extension pg_cron dan pg_net di Dashboard (Database > Extensions).

create extension if not exists pg_cron;
create extension if not exists pg_net;

-- Simpan konfigurasi di vault (disarankan) atau ganti literal di bawah.
-- Contoh dengan vault:
-- select vault.create_secret('https://<PROJECT_REF>.supabase.co', 'project_url');
-- select vault.create_secret('<DAILY_NOTIFY_SECRET>', 'daily_notify_secret');

-- Hapus job lama jika ada.
do $$
begin
  if exists (select 1 from cron.job where jobname = 'daily-forecast-notify') then
    perform cron.unschedule('daily-forecast-notify');
  end if;
end $$;

-- Jadwal: 00:00 UTC = 07:00 WIB. Sesuaikan jika perlu.
select cron.schedule(
  'daily-forecast-notify',
  '0 0 * * *',
  $$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url')
           || '/functions/v1/daily-forecast-notify',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-job-secret', (select decrypted_secret from vault.decrypted_secrets where name = 'daily_notify_secret')
    ),
    body := jsonb_build_object('source', 'pg_cron')
  );
  $$
);

-- Uji manual (jalankan sekali, tanpa pg_cron):
-- select net.http_post(
--   url := 'https://<PROJECT_REF>.supabase.co/functions/v1/daily-forecast-notify',
--   headers := '{"Content-Type":"application/json","x-job-secret":"<DAILY_NOTIFY_SECRET>"}'::jsonb,
--   body := '{"dry_run": true}'::jsonb
-- );
