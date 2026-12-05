"use client";

import { useFormStatus } from "react-dom";

export function TombolKirim({
  children,
  pending = "Memproses…",
  className = "",
}: {
  children: React.ReactNode;
  pending?: string;
  className?: string;
}) {
  const { pending: sedangKirim } = useFormStatus();
  return (
    <button
      type="submit"
      disabled={sedangKirim}
      aria-busy={sedangKirim}
      className={`${className} disabled:cursor-not-allowed disabled:opacity-60`}
    >
      {sedangKirim ? pending : children}
    </button>
  );
}
