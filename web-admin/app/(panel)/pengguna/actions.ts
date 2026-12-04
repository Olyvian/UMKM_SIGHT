"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

function tujuanAman(value: FormDataEntryValue | null) {
  const url = String(value ?? "");
  return url.startsWith("/pengguna") ? url : "/pengguna";
}

function kembali(url: string, parameter: string) {
  return `${url}${url.includes("?") ? "&" : "?"}${parameter}`;
}

export async function ubahPeran(formData: FormData) {
  const tujuan = tujuanAman(formData.get("kembali"));
  const supabase = await createClient();
  const { error } = await supabase.rpc("admin_set_role", {
    p_user: String(formData.get("userId")),
    p_role: String(formData.get("role")),
  });

  revalidatePath("/pengguna");
  if (error) redirect(kembali(tujuan, `galat=${encodeURIComponent(error.message)}`));
  redirect(kembali(tujuan, "ok=peran"));
}

export async function ubahStatus(formData: FormData) {
  const tujuan = tujuanAman(formData.get("kembali"));
  const supabase = await createClient();
  const { error } = await supabase.rpc("admin_set_active", {
    p_user: String(formData.get("userId")),
    p_active: formData.get("aktif") === "true",
  });

  revalidatePath("/pengguna");
  if (error) redirect(kembali(tujuan, `galat=${encodeURIComponent(error.message)}`));
  redirect(kembali(tujuan, "ok=status"));
}
