function Blok({ className = "" }: { className?: string }) {
  return <div className={`animate-pulse rounded-lg bg-track ${className}`} />;
}

export default function Memuat() {
  return (
    <div role="status" aria-live="polite" aria-label="Memuat halaman">
      <div className="mb-6 flex flex-col gap-2">
        <Blok className="h-6 w-48" />
        <Blok className="h-3 w-72" />
      </div>

      <div className="grid grid-cols-4 gap-4">
        {Array.from({ length: 4 }, (_, i) => (
          <div key={i} className="flex min-h-[104px] flex-col justify-between rounded-xl border border-border bg-surface p-[18px]">
            <Blok className="h-3 w-24" />
            <Blok className="h-6 w-16" />
            <Blok className="h-2.5 w-32" />
          </div>
        ))}
      </div>

      <div className="mt-4 grid grid-cols-[1fr_384px] gap-4">
        <div className="flex flex-col gap-4 rounded-xl border border-border bg-surface p-5">
          <Blok className="h-4 w-40" />
          {Array.from({ length: 5 }, (_, i) => (
            <Blok key={i} className="h-9 w-full" />
          ))}
        </div>
        <div className="flex flex-col gap-4 rounded-xl border border-border bg-surface p-5">
          <Blok className="h-4 w-32" />
          {Array.from({ length: 4 }, (_, i) => (
            <Blok key={i} className="h-3 w-full" />
          ))}
        </div>
      </div>

      <span className="sr-only">Memuat…</span>
    </div>
  );
}
