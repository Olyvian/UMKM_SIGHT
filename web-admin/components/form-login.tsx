"use client";

import { useFormStatus } from "react-dom";
import { Spinner } from "@/components/spinner";

function Overlay() {
  const { pending } = useFormStatus();
  if (!pending) return null;
  return (
    <div
      role="status"
      aria-live="polite"
      className="fixed inset-0 z-50 flex flex-col items-center justify-center gap-3 bg-surface/70 backdrop-blur-sm"
    >
      <Spinner className="h-8 w-8 text-primary" />
      <p className="text-[13px] font-medium text-muted">Memeriksa akun…</p>
    </div>
  );
}

function TombolMasuk() {
  const { pending } = useFormStatus();
  return (
    <button
      type="submit"
      disabled={pending}
      aria-busy={pending}
      className="mt-2 flex h-[46px] items-center justify-center gap-2 rounded-lg bg-primary text-[13px] font-semibold text-white transition hover:bg-primary-dark disabled:cursor-not-allowed disabled:opacity-70"
    >
      {pending && <Spinner />}
      {pending ? "Memeriksa akun…" : "Masuk"}
    </button>
  );
}

export function FormLogin({ action }: { action: (formData: FormData) => Promise<void> }) {
  return (
    <form action={action} className="mt-8 flex flex-col gap-5">
      <label className="flex flex-col gap-1.5">
        <span className="text-xs font-medium text-muted">Email admin</span>
        <input
          name="email"
          type="email"
          required
          autoComplete="email"
          placeholder="admin@umkmsight.id"
          className="h-[42px] rounded-lg border border-border bg-surface px-3 text-[13px] outline-none placeholder:text-tertiary focus:border-primary focus:ring-2 focus:ring-primary-soft"
        />
      </label>

      <label className="flex flex-col gap-1.5">
        <span className="text-xs font-medium text-muted">Kata sandi</span>
        <input
          name="password"
          type="password"
          required
          autoComplete="current-password"
          placeholder="••••••••••"
          className="h-[42px] rounded-lg border border-border bg-surface px-3 text-[13px] outline-none placeholder:text-tertiary focus:border-primary focus:ring-2 focus:ring-primary-soft"
        />
      </label>

      <TombolMasuk />
      <Overlay />
    </form>
  );
}
