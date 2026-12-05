"use client";

import { useRouter } from "next/navigation";
import { useTransition } from "react";
import { Spinner } from "@/components/spinner";

export function FormCari({ q, peran }: { q: string; peran: string }) {
  const router = useRouter();
  const [sedangCari, mulaiCari] = useTransition();

  function kirim(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const data = new FormData(event.currentTarget);
    const params = new URLSearchParams();
    const kata = String(data.get("q") ?? "").trim();
    const pilihan = String(data.get("peran") ?? "");
    if (kata) params.set("q", kata);
    if (pilihan) params.set("peran", pilihan);
    const query = params.toString();
    mulaiCari(() => router.push(`/pengguna${query ? `?${query}` : ""}`));
  }

  return (
    <form
      onSubmit={kirim}
      aria-busy={sedangCari}
      className="mb-4 flex flex-wrap items-center gap-3 rounded-xl border border-border bg-surface p-4"
    >
      <input
        name="q"
        defaultValue={q}
        placeholder="Cari nama pengguna"
        className="h-10 w-80 rounded-lg border border-border bg-bg px-3 text-[13px] outline-none placeholder:text-tertiary focus:border-primary focus:ring-2 focus:ring-primary-soft"
      />
      <select
        name="peran"
        defaultValue={peran}
        className="h-10 rounded-lg border border-border bg-surface px-3 text-[13px] outline-none focus:border-primary focus:ring-2 focus:ring-primary-soft"
      >
        <option value="">Peran: Semua</option>
        <option value="OWNER">Pemilik toko</option>
        <option value="ADMIN">Admin</option>
      </select>
      <button
        type="submit"
        disabled={sedangCari}
        className="flex h-10 items-center gap-2 rounded-lg bg-primary px-5 text-[13px] font-semibold text-white hover:bg-primary-dark disabled:cursor-not-allowed disabled:opacity-70"
      >
        {sedangCari && <Spinner />}
        {sedangCari ? "Mencari…" : "Terapkan"}
      </button>
    </form>
  );
}
