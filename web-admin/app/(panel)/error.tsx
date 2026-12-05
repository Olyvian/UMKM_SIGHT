"use client";

import { useEffect } from "react";

export default function ErrorPanel({
  error,
  reset,
}: {
  error: Error & { digest?: string };
  reset: () => void;
}) {
  useEffect(() => {
    console.error(error);
  }, [error]);

  return (
    <div role="alert" className="mx-auto mt-16 max-w-[480px] rounded-xl border border-border bg-surface p-8 text-center">
      <h2 className="text-lg font-bold text-text">Halaman gagal dimuat</h2>
      <p className="mt-2 text-[13px] text-muted">
        Terjadi kesalahan saat mengambil data. Coba muat ulang; kalau masih gagal, hubungi tim.
      </p>
      {error.digest && <p className="mt-3 font-mono text-[11px] text-tertiary">Kode: {error.digest}</p>}
      <button
        type="button"
        onClick={reset}
        className="mt-6 h-10 rounded-lg bg-primary px-5 text-[13px] font-semibold text-white hover:bg-primary-dark"
      >
        Coba lagi
      </button>
    </div>
  );
}
