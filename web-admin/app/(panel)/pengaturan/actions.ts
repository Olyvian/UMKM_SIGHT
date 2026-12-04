"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

function balik(pesan: string, nilai: "galat" | "ok"): never {
  redirect(`/pengaturan?${nilai}=${encodeURIComponent(pesan)}`);
}

export async function ubahNama(formData: FormData) {
  const nama = String(formData.get("nama") ?? "").trim();
  if (nama.length < 2) balik("Nama minimal 2 karakter.", "galat");

  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();
  if (!user) redirect("/login");

  const { error } = await supabase.from("profiles").update({ name: nama }).eq("id", user.id);
  if (error) balik(error.message, "galat");

  revalidatePath("/pengaturan", "layout");
  balik("Nama diperbarui.", "ok");
}

export async function ubahSandi(formData: FormData) {
  const sandi = String(formData.get("sandi") ?? "");
  const ulang = String(formData.get("ulang") ?? "");
  if (sandi.length < 8) balik("Kata sandi minimal 8 karakter.", "galat");
  if (sandi !== ulang) balik("Konfirmasi kata sandi tidak sama.", "galat");

  const supabase = await createClient();
  const { error } = await supabase.auth.updateUser({ password: sandi });
  if (error) balik(error.message, "galat");

  balik("Kata sandi diperbarui.", "ok");
}
