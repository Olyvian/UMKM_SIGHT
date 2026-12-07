import { createClient } from "npm:@supabase/supabase-js@2";

type StoreRow = {
  id: string;
  user_id: string;
  alert_threshold_days: number | null;
  notify_low_stock: boolean | null;
};

type ProductRow = {
  id: string;
  name: string;
  stock_code: string;
  current_stock: number;
  reorder_threshold: number;
  is_active: boolean;
};

type ForecastRow = {
  id: string;
  generated_at: string;
  days_until_stockout: number | null;
};

type Candidate = {
  product: ProductRow;
  forecast: ForecastRow | null;
  reason: "PREDIKSI_HABIS";
  days_until_stockout: number | null;
};

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const ML_API_URL = (Deno.env.get("ML_API_URL") ?? "").replace(/\/$/, "");
const ML_API_SECRET = Deno.env.get("ML_API_SECRET") ?? "";
const JOB_SECRET = Deno.env.get("DAILY_NOTIFY_SECRET") ?? "";
const FCM_PROJECT_ID = Deno.env.get("FCM_PROJECT_ID") ?? "";
const FCM_CLIENT_EMAIL = Deno.env.get("FCM_CLIENT_EMAIL") ?? "";
const FCM_PRIVATE_KEY = (Deno.env.get("FCM_PRIVATE_KEY") ?? "").replace(/\\n/g, "\n");

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function isFresh(generatedAt: string, maxAgeHours: number) {
  const t = new Date(generatedAt).getTime();
  if (Number.isNaN(t)) return false;
  return Date.now() - t <= maxAgeHours * 60 * 60 * 1000;
}

function base64UrlEncode(input: Uint8Array | string) {
  const bytes = typeof input === "string" ? new TextEncoder().encode(input) : input;
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

async function getFcmAccessToken(): Promise<string | null> {
  if (!FCM_PROJECT_ID || !FCM_CLIENT_EMAIL || !FCM_PRIVATE_KEY) return null;
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: "RS256", typ: "JWT" };
  const payload = {
    iss: FCM_CLIENT_EMAIL,
    sub: FCM_CLIENT_EMAIL,
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
  };
  const encHeader = base64UrlEncode(JSON.stringify(header));
  const encPayload = base64UrlEncode(JSON.stringify(payload));
  const signingInput = `${encHeader}.${encPayload}`;
  const pem = FCM_PRIVATE_KEY.replace("-----BEGIN PRIVATE KEY-----", "").replace("-----END PRIVATE KEY-----", "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(signingInput));
  const jwt = `${signingInput}.${base64UrlEncode(new Uint8Array(sig))}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion: jwt }),
  });
  if (!res.ok) {
    console.error("FCM token error", res.status, await res.text());
    return null;
  }
  const data = await res.json();
  return typeof data.access_token === "string" ? data.access_token : null;
}

async function sendFcm(accessToken: string, token: string, payload: { title: string; body: string; data: Record<string, string> }) {
  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${FCM_PROJECT_ID}/messages:send`, {
    method: "POST",
    headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" },
    body: JSON.stringify({
      message: { token, notification: { title: payload.title, body: payload.body }, data: payload.data, android: { priority: "HIGH" } },
    }),
  });
  if (!res.ok) {
    const text = await res.text();
    return { ok: false as const, status: res.status, error: text };
  }
  return { ok: true as const };
}

async function syncStoreForecast(storeId: string) {
  if (!ML_API_URL) return { skipped: true as const, reason: "ML_API_URL not set" };
  const res = await fetch(`${ML_API_URL}/sync-store/${storeId}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", ...(ML_API_SECRET ? { "X-Admin-Api-Key": ML_API_SECRET } : {}) },
    body: JSON.stringify({ horizon_days: 7, lead_time_days: 3, use_sarima: true }),
  });
  const text = await res.text();
  if (!res.ok) return { ok: false as const, status: res.status, error: text };
  return { ok: true as const, body: text.slice(0, 300) };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const provided = req.headers.get("x-job-secret") ?? "";
  if (!JOB_SECRET || provided !== JOB_SECRET) return json({ error: "Unauthorized" }, 401);
  if (!SUPABASE_URL || !SERVICE_ROLE_KEY) return json({ error: "Missing SUPABASE_URL/SUPABASE_SERVICE_ROLE_KEY" }, 500);

  const body = await req.json().catch(() => ({}));
  const onlyStoreId = typeof body?.store_id === "string" ? body.store_id : null;
  const dryRun = body?.dry_run === true;

  const supabase = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, { auth: { persistSession: false, autoRefreshToken: false } });

  const notificationId = typeof body?.notification_id === "string" ? body.notification_id : null;
  if (notificationId) {
    const { data: n, error: nError } = await supabase.from("notifications").select("id,user_id,product_id,type,title,message").eq("id", notificationId).single();
    if (nError || !n) return json({ error: nError?.message ?? "Notification not found" }, 404);
    const accessToken = dryRun ? null : await getFcmAccessToken();
    if (!accessToken) return json({ ok: true, pushed: 0, pushSkipped: 1 });
    const { data: tokens } = await supabase.from("device_tokens").select("fcm_token").eq("user_id", n.user_id);
    let pushed = 0;
    let pushSkipped = 0;
    for (const row of (tokens ?? []) as Array<{ fcm_token: string }>) {
      const result = await sendFcm(accessToken, row.fcm_token, {
        title: n.title, body: n.message,
        data: { notification_id: n.id, product_id: n.product_id ?? "", type: n.type },
      });
      if (result.ok) pushed++; else pushSkipped++;
    }
    return json({ ok: true, pushed, pushSkipped });
  }

  const maxAgeHours = Number(Deno.env.get("FORECAST_MAX_AGE_HOURS") ?? "24");
  const dedupeHours = Number(Deno.env.get("NOTIFY_DEDUPE_HOURS") ?? "24");
  const dedupeSince = new Date(Date.now() - dedupeHours * 60 * 60 * 1000).toISOString();

  let storesQuery = supabase.from("stores").select("id,user_id,alert_threshold_days,notify_low_stock");
  if (onlyStoreId) storesQuery = storesQuery.eq("id", onlyStoreId);
  const { data: stores, error: storesError } = await storesQuery;
  if (storesError) return json({ error: storesError.message }, 500);

  const fcmAccessToken = dryRun ? null : await getFcmAccessToken();
  const summary = { stores: stores?.length ?? 0, synced: 0, candidates: 0, inserted: 0, deduped: 0, pushed: 0, pushSkipped: 0, dryRun, errors: [] as string[] };

  for (const store of (stores ?? []) as StoreRow[]) {
    const threshold = Math.max(1, Math.min(30, Number(store.alert_threshold_days ?? 3)));
    const syncResult = await syncStoreForecast(store.id).catch((e) => ({ ok: false as const, status: 0, error: String(e) }));
    if ((syncResult as { ok?: boolean }).ok) summary.synced++;

    const { data: products, error: productsError } = await supabase
      .from("products")
      .select("id,name,stock_code,current_stock,reorder_threshold,is_active")
      .eq("store_id", store.id)
      .eq("is_active", true);
    if (productsError) { summary.errors.push(`products ${store.id}: ${productsError.message}`); continue; }

    for (const product of (products ?? []) as ProductRow[]) {
      const { data: forecasts, error: forecastError } = await supabase
        .from("forecasts")
        .select("id,generated_at,days_until_stockout")
        .eq("product_id", product.id)
        .order("generated_at", { ascending: false })
        .limit(1);
      if (forecastError) { summary.errors.push(`forecast ${product.id}: ${forecastError.message}`); continue; }
      const forecast = ((forecasts ?? [])[0] as ForecastRow | undefined) ?? null;
      const byForecast = !!forecast && forecast.days_until_stockout !== null && forecast.days_until_stockout <= threshold && isFresh(forecast.generated_at, maxAgeHours);
      // GAP-05 fokus pada prediksi habis (RESTOCK_ALERT). STOK_DI_BAWAH_AMBANG sudah ditangani trigger _notify_stock().
      if (!byForecast) continue;
      if (store.notify_low_stock === false) continue; // hormati preferensi notifikasi stok toko

      summary.candidates++;
      const type = "RESTOCK_ALERT";
      const { data: existing, error: existingError } = await supabase
        .from("notifications")
        .select("id")
        .eq("product_id", product.id)
        .eq("type", type)
        .eq("is_read", false)
        .gte("sent_at", dedupeSince)
        .limit(1);
      if (existingError) { summary.errors.push(`dedupe ${product.id}: ${existingError.message}`); continue; }
      if ((existing ?? []).length > 0) { summary.deduped++; continue; }

      const title = "Perlu restock segera";
      const message = `Stok ${product.name} diprediksi habis dalam ${forecast!.days_until_stockout} hari. Segera lakukan restock.`;
      if (dryRun) { summary.inserted++; continue; }

      const { data: inserted, error: insertError } = await supabase
        .from("notifications")
        .insert({ user_id: store.user_id, product_id: product.id, forecast_id: forecast!.id, type, title, message, is_read: false })
        .select("id")
        .single();
      if (insertError) { summary.errors.push(`insert ${product.id}: ${insertError.message}`); continue; }
      summary.inserted++;

      if (!fcmAccessToken) { summary.pushSkipped++; continue; }
      const { data: tokens } = await supabase.from("device_tokens").select("fcm_token").eq("user_id", store.user_id);
      for (const row of (tokens ?? []) as Array<{ fcm_token: string }>) {
        const result = await sendFcm(fcmAccessToken, row.fcm_token, {
          title, body: message,
          data: { notification_id: inserted.id, product_id: product.id, type, reason: "PREDIKSI_HABIS" },
        });
        if (result.ok) summary.pushed++; else summary.pushSkipped++;
      }
    }
  }

  return json({ ok: true, ...summary });
});
