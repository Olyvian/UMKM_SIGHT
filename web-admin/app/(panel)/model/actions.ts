"use server";

import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";

export type TrainActionResult = {
  ok: boolean;
  message: string;
};

const DEFAULT_ML_API_URL =
  "https://umkm-sight-ml.salmonmoss-d3ce1eae.japaneast.azurecontainerapps.io";

export async function latihUlangModel(): Promise<TrainActionResult> {
  const supabase = await createClient();
  const { data: isAdmin, error: authErr } = await supabase.rpc("is_admin");
  if (authErr || !isAdmin) {
    return { ok: false, message: "Akses ditolak: hanya ADMIN yang dapat melatih ulang model." };
  }

  const mlUrl = (process.env.ML_API_URL || DEFAULT_ML_API_URL).replace(/\/+$/, "");
  const secret = process.env.ML_API_SECRET?.trim() ?? "";

  try {
    const headers: Record<string, string> = {
      "Content-Type": "application/json",
    };
    if (secret) {
      headers["X-Admin-Api-Key"] = secret;
    }

    const res = await fetch(`${mlUrl}/train`, {
      method: "POST",
      headers,
      body: JSON.stringify({ horizon_days: 7, use_sarima: true }),
      cache: "no-store",
    });

    const data = (await res.json().catch(() => ({}))) as {
      detail?: string;
      products_trained?: number;
      avg_mape_pct?: number | null;
      activated_in_supabase?: boolean;
    };

    if (!res.ok) {
      return {
        ok: false,
        message: data.detail || `ML Service merespons HTTP ${res.status}.`,
      };
    }

    revalidatePath("/model");
    revalidatePath("/dasbor");

    const mapeText = data.avg_mape_pct != null ? `${data.avg_mape_pct}%` : "—";
    const statusText = data.activated_in_supabase
      ? "Model baru langsung diaktifkan."
      : "Disimpan sebagai arsip.";
    return {
      ok: true,
      message: `Pelatihan selesai (${data.products_trained ?? 0} produk, rata-rata MAPE ${mapeText}). ${statusText}`,
    };
  } catch (err) {
    return {
      ok: false,
      message: `Gagal menghubungi ML Service: ${err instanceof Error ? err.message : "Koneksi gagal"}`,
    };
  }
}
